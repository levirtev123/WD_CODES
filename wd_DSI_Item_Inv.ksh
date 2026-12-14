#!/bin/ksh
trap "kill -15 0; exit 15" 1 2 3 15

######################################################################################################################################
###
###  Name        : wd_DSI_Item_Inv.ksh
###  Author      : Brian Kimbel
###  Date        : 20 March, 2012
###  Description : Copy source file to external table directory, MERGE external table to oracle table WD_ECOM_ITEM_STYLE, archive
###                source file. Source file prefix is a parameter for this program (expecting files with timestamp in filename)
###
###  Brian Kimbel  25-APR-18: Updated for v16
######################################################################################################################################

date

PROGRAM=`basename $0`
USAGE="\n 
         ##################################################################\n
         USAGE: \n
                       $PROGRAM <connect> <file_name_prefix>\n
                         connect          = user/pass@db \n
                         file_name_prefix = File Name (ex: SIMBA_ITEM_EXT ) \n
         ##################################################################\n"

# Test for the number of input arguments
if [ $# -lt 2 ]
then
   echo
   echo Number of input parameters: $#
   echo
   echo -e $USAGE
   exit 1
fi


# Connect string....
UP="${1}"

# Date...
DT=`date +"%Y%m%d"`
DTT=`date +"%Y%m%d_%H%M%S"`

# Log file...
logfile=`date +%h_%d.log`
logdate=`date +"%a %h %d %T"`
LOG=$MMHOME/log/${logfile}
ERR=$MMHOME/error/err.${PROGRAM}.`date +'%b_%d'`

## Get external directory path...
(
 sqlplus -s ${UP} <<-ENDSQL
 SET HEADING OFF FEEDBACK OFF VERIFY OFF SHOWMODE OFF
 SET PAGESIZE 0 LINESIZE 550 SQLPROMPT "" ECHO OFF TERMOUT OFF
 select directory_path from dba_directories where directory_name = 'WD_INTERFACE_DATA';
 QUIT;
ENDSQL
) | read WD_INTERFACE_DATA

# Archive Dir...
ARCHDIR=${WD_INTERFACE_DATA}"/../../inbound/archive/dsi"

# Inbound files..
INDIR=${WD_INTERFACE_DATA}"/../../inbound/dsi"

EXTTABFILE=SIMBA_ITEM_EXT.csv
EXTTABPATHFILE=${INDIR}/${EXTTABFILE}
FILEPREFIX=${2}

fCount=`ls -1 ${INDIR} 2>/dev/null | egrep "${FILEPREFIX}*" | wc -l`	## check to see if there are files to process

if [ ${fCount} -eq 0 ]; then											## if no files, display message and get out
   echo NO ${FILEPREFIX} FILES TO PROCESS
   exit 0
fi

echo "  " | tee -a ${LOG}
echo "-- ==========================================================================" | tee -a ${LOG}
echo "Start ${0}: `date`" | tee -a ${LOG}


Merge()
{
plsql_result=`$ORACLE_HOME/bin/sqlplus -s ${UP} <<FINITO
      whenever sqlerror exit 1
      set echo off 
      set feedback off 
      set termout off 
      set verify off 
      set pages 0 
      set lines 5000
      VARIABLE outtext VARCHAR2(4000)
  DECLARE
    O_error_message  RTK_ERRORS.RTK_TEXT%TYPE;
    L_program        varchar2(64)     := 'Anonymous Block - MERGE';
    L_date           DATE := TO_DATE('${DTT}', 'YYYYMMDD_HH24MISS');
    O_status         VARCHAR2(1);
    O_count          NUMBER;
  BEGIN
     MERGE
     INTO  wd_ecom_item_style dest
     USING wd_ecom_item_result_ext src
     ON (    dest.item = src.item)
     WHEN MATCHED THEN 
                UPDATE
                   SET dest.ip_color            = src.ip_color,
                       dest.ip_size             = src.ip_size,
                       dest.ip_desc             = src.upc_desc,
                       dest.stock_on_hand       = src.stock_on_hand,
                       dest.created_in_ip       = L_date
      WHEN NOT MATCHED THEN
                INSERT 
                       (dest.item,
                        dest.ip_class,
                        dest.ip_vendor,
                        dest.ip_style,
                        dest.ip_color,
                        dest.ip_size,
                        dest.ip_desc,
                        dest.export_date,
                        dest.created_in_ip,
                        dest.stock_on_hand)
                VALUES (src.item,
                        src.ip_class,
                        src.ip_vendor,
                        src.ip_style,
                        src.ip_color,
                        src.ip_size,
                        src.upc_desc,
                        NULL,          -- export_date
                        L_date,        -- created_in_ip
                        src.stock_on_hand);

    O_count := SQL%ROWCOUNT;
    :outtext := 'TRUE  : '||O_count||' rows of WD_ECOM_ITEM_STYLE table merged';
    
    UPDATE wd_ecom_item_static SET style_load_date = sysdate;

    COMMIT;

  EXCEPTION
    when OTHERS then
       O_error_message := SQL_LIB.CREATE_MSG('PACKAGE_ERROR',
                                              SQLERRM,
                                              L_program,
                                              to_char(SQLCODE));
       :outtext := 'FALSE DSI_MERGE_RESULTS_ERROR: WD_ECOM_ITEM_STYLE ' || O_error_message;
  END;
  /
  
  print :outtext
  exit
FINITO`

len=`expr length "$plsql_result"`

logdate=`date +"%a %h %d %T"`
if [ `echo "$plsql_result" | grep -i 'ERROR' | wc -l` -eq 1 ]
then
   echo "$logdate Program: $PROGRAM: Package call errors for PL/SQL block " | tee -a $LOG
   err_msg=`expr substr "$plsql_result" 7 "$len"`
   echo "$logdate Program: $PROGRAM: $err_msg "  | tee -a $ERR
   return 1
else
   if [ `echo "$plsql_result" | grep 'FALSE' | wc -l` -eq 1 ]
   then
      echo "$logdate Program: $prog: Terminated with errors for $PROGRAM  " | tee -a $LOG
      err_msg=`expr substr "$plsql_result" 7 "$len"`
      echo "$logdate Program: $PROGRAM: $err_msg  "  | tee -a $ERR
      return 1
   else
      err_msg=`expr substr "$plsql_result" 7 "$len"`
      echo "$logdate Program: $PROGRAM: Terminated OK $err_msg " | tee -a $LOG
      return 0
   fi
fi

} # end merge

#   filename=   `ls -1 ${INDIR} 2>/dev/null | egrep "${FILEPREFIX}*"`           ## find the file with FILEPREFIX in its name
for filename in `ls -r1 ${INDIR} 2>/dev/null | egrep "${FILEPREFIX}*"`  ## find each file with FILEPREFIX in its name, processing older files first
do
   touch ${WD_INTERFACE_DATA}/${EXTTABFILE}                                ## initialize external table file file, just in case it's missing
   chmod 775 ${WD_INTERFACE_DATA}/${EXTTABFILE}                            ## make sure it's accessible
   cp ${INDIR}/${filename} ${WD_INTERFACE_DATA}/${EXTTABFILE}              ## and copy the source file to the external table file

   error_code=0
   Merge
   error_code=$?
   if [ $error_code -ne 0 ]; then
      echo =====================================================================
      echo Merging table failed - error code = $error_code
      echo =====================================================================
      exit 1
   else
      echo "Merge file to table....successful" | tee -a ${LOG}
   fi

   error_code=0
   echo "Archiving file ${INDIR}/${filename} to dir ${ARCHDIR}/${filename}...." | tee -a ${LOG}
   mv $INDIR/${filename} ${ARCHDIR}/${filename}
   error_code=$?
   if [ $error_code -ne 0 ]; then
      echo =====================================================================
      echo Moving files failed - error code = $error_code
      echo =====================================================================
      exit 1
   else
      echo "Archiving file to dir....successful" | tee -a ${LOG}
   fi
done

echo "End ${0}: ${option}  `date`" | tee -a ${LOG}

return $?
