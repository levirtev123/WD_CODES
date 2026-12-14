#!/bin/ksh
trap "kill -15 0; exit 15" 1 2 3 15


PROGRAM=`basename $0`

######################################################################################################################################
###
###  Name        : wd_DSI_Item_Err.ksh
###  Author      : Vittal Setlur
###  Date        : 25 March, 2012
###  Description : This script will read a file produced by IP item validation and stage it for external table (WD_ECOM_ITEM_ERROR_EXT)
###                before uploading to WD_ECOM_ITEM_ERROR table..
###                This script does the following:
###                    MERGE   : Merges data from the external tables to regular tables in the WDPR schema (WD_IC_* tables)
###                    PURGE   : Purges date from the WD_IC_* tables that are older than the passed in days.
###
###  Brian Kimbel  25-APR-18: Updated for v16
###                13-AUG-18: Remove PURGE option
######################################################################################################################################

date
#######################################################################
USAGE="\n 
              For option: MERGE: \n
                  $PROGRAM <InFile-prefix> <archive_dir> \n\n
              ####################################################################### \n
               InFile-prefix    = prefix of the input-file with full path (ex: /opt/apps/datastg/LATEST/interfaces/external/work/SIMBA_ITEM_ERROR) \n
               Archive_path     = path of the archive for the SIMBA_ITEM_ERROR* without trailing slash (ex: /opt/apps/datastg/LATEST/interfaces/inbound/archive/dsi ) \n
              ####################################################################### \n \n "

if [ $# -lt 2 ]
then
   echo Number of input parameters: $#
   echo -e $USAGE
   exit 1
fi

# Log file...
logfile=`date +%h_%d.log`
logdate=`date +"%a %h %d %T"`
LOG=$MMHOME/log/${logfile}
ERR=$MMHOME/error/err.${PROGRAM}.`date +'%b_%d'`

# Date...
DT=`date +"%Y%m%d"`
DTT=`date +"%Y%m%d_%H%M%S"`

## Get external directory path...
(
 sqlplus -s ${UP} <<-ENDSQL
 SET HEADING OFF FEEDBACK OFF VERIFY OFF SHOWMODE OFF
 SET PAGESIZE 0 LINESIZE 550 SQLPROMPT "" ECHO OFF TERMOUT OFF
 select directory_path 
   from dba_directories 
  where directory_name = 'WD_INTERFACE_DATA';
 QUIT;
ENDSQL
) | read WD_INTERFACE_DATA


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
    L_date           DATE := sysdate;
    O_status         VARCHAR2(1);
    O_count          NUMBER;
  BEGIN
     MERGE
     INTO  wd_ecom_item_error dest
     USING wd_ecom_item_error_ext src
     ON (  dest.item = src.item and
           dest.error_msg = src.error_msg)
     WHEN NOT MATCHED THEN
                   INSERT (
                       dest.SELLING_CHANNEL,
                       dest.IP_DEPT,
                       dest.IP_DEPT_DESC,
                       dest.IP_CLASS,
                       dest.IP_CLASS_NAME,
                       dest.IP_VENDOR,
                       dest.IP_STYLE,
                       dest.VPN,
                       dest.IP_SUBCLASS,
                       dest.IP_SUBCLASS_NAME,
                       dest.PARENT,
                       dest.PARENT_DESC,
                       dest.ITEM,
                       dest.UPC_DESC,
                       dest.REFERENCE,
                       dest.IP_COLOR,
                       dest.IP_COLOR_DESC,
                       dest.IP_SIZE,
                       dest.IP_SIZE_DESC,
                       dest.IP_COORDINATE,
                       dest.ORIGIN_COUNTRY_ID,
                       dest.IP_CHARACTER,
                       dest.IP_CHARACTER_DESC,
                       dest.SAP_ISSUE_CODE,
                       dest.TDS_COST,
                       dest.TDS_US_RETAIL,
                       dest.TDS_CA_RETAIL,
                       dest.DLR_RETAIL,
                       dest.CASE_PACK_QTY,
                       dest.INNER_QTY,
                       dest.CARTON_TYPE,
                       dest.WEIGHT,
                       dest.HEIGHT,
                       dest.LENGTH,
                       dest.WIDTH,
                       dest.DEVELOPED_BY,
                       dest.DOMESTIC_IMPORT,
                       dest.GENDER,
                       dest.PROMO_CODE,
                       dest.TICKET_CODE,
                       dest.TARGET_AGE,
                       dest.LOCATION_SPECIFIC,
                       dest.OFFER_EFFECTIVE_DATE,
                       dest.SO_CONTROL,
                       dest.DROP_SHIP,
                       dest.ITEM_SHIP_ALONE,
                       dest.SPECIAL_HANDLING,
                       dest.SPECIAL_HANDLING_CODE,
                       dest.SUPPRESS_BO_CARD,
                       dest.UPSELL_TEXT,
                       dest.LONG_SKU_CLASS,
                       dest.USER_FIELD_1,
                       dest.USER_FIELD_2,
                       dest.ERROR_MSG,
                       dest.LOAD_DATE,
                       dest.FIXED_DATE)
             VALUES   (TO_NUMBER(REPLACE(REPLACE(src.SELLING_CHANNEL, '_'), '"')),
                       src.IP_DEPT,
                       src.IP_DEPT_DESC,
                       src.IP_CLASS,
                       src.IP_CLASS_NAME,
                       src.IP_VENDOR,
                       src.IP_STYLE,
                       src.VPN,
                       src.IP_SUBCLASS,
                       src.IP_SUBCLASS_NAME,
                       src.PARENT,
                       src.PARENT_DESC,
                       src.ITEM,
                       src.UPC_DESC,
                       src.REFERENCE,
                       src.IP_COLOR,
                       src.IP_COLOR_DESC,
                       src.IP_SIZE,
                       src.IP_SIZE_DESC,
                       src.IP_COORDINATE,
                       src.ORIGIN_COUNTRY_ID,
                       src.IP_CHARACTER,
                       src.IP_CHARACTER_DESC,
                       src.SAP_ISSUE_CODE,
                       src.TDS_COST,
                       src.TDS_US_RETAIL,
                       src.TDS_CA_RETAIL,
                       src.DLR_RETAIL,
                       src.CASE_PACK_QTY,
                       src.INNER_QTY,
                       src.CARTON_TYPE,
                       src.WEIGHT,
                       src.HEIGHT,
                       src.LENGTH,
                       src.WIDTH,
                       src.DEVELOPED_BY,
                       src.DOMESTIC_IMPORT,
                       UPPER(SUBSTR(src.GENDER, 1,1)),
                       src.PROMO_CODE,
                       src.TICKET_CODE,
                       src.TARGET_AGE,
                       src.LOCATION_SPECIFIC,
                       src.OFFER_EFFECTIVE_DATE,
                       src.SO_CONTROL,
                       src.DROP_SHIP,
                       src.ITEM_SHIP_ALONE,
                       src.SPECIAL_HANDLING,
                       src.SPECIAL_HANDLING_CODE,
                       src.SUPPRESS_BO_CARD,
                       src.UPSELL_TEXT,
                       src.LONG_SKU_CLASS,
                       src.USER_FIELD_1,
                       src.USER_FIELD_2,
                       REPLACE(src.ERROR_MSG, '"'),
                       L_Date,
                       NULL);

    O_count := SQL%ROWCOUNT;
    :outtext := 'TRUE  : '||O_count||' rows of WD_ECOM_ITEM_ERROR table merged';

    COMMIT;

  EXCEPTION
    when OTHERS then
       O_error_message := SQL_LIB.CREATE_MSG('PACKAGE_ERROR',
                                              SQLERRM,
                                              L_program,
                                              to_char(SQLCODE));
       :outtext := 'FALSE DSI_MERGE_RESULTS_ERROR: WD_ECOM_ITEM_ERROR ' || O_error_message;
  END;
  /
  
  print :outtext
  exit
FINITO`

len=`expr length "$plsql_result"`

logdate=`date +"%a %h %d %T"`
if [ `echo "$plsql_result" | grep -i 'ERROR' | grep -v WD_ECOM_ITEM_ERROR | wc -l` -eq 1 ]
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


InFile="${1}"

## parse out filenames..
INFILE="`basename ${InFile}`"

## Archive folder...
ARCHDIR="${2}"

# Check if file exists...
if [ ! -s ${InFile}* ]
then
  echo "No ${InFile} Files to merge today"
  exit
fi

# echo "DEBUG: Infile: ${InFile}* "
# echo "DEBUG: wd_ecom_item_error.txt: ${WD_INTERFACE_DATA}/wd_ecom_item_error.txt "
## Move file s to external folder (/u02/interfaces/external/data)...
cat ${InFile}* > ${WD_INTERFACE_DATA}/wd_ecom_item_error.txt 2>&1

chmod 777 ${WD_INTERFACE_DATA}/wd_ecom_item_error.txt 2> /dev/null

Merge | tee -a ${LOG}
if [ $? -ne 0 ]
then
  echo =====================================================================
  echo Merging table failed - error code = $error_code 
  echo ===================================================================== 
  exit 1 
else 
  echo "Merge file to table....successful" | tee -a ${LOG}
fi

echo "Archiving file ${InFile}* to dir ${ARCHDIR}..." | tee -a ${LOG}
for F in `ls -1 ${InFile}*`
do
   mv ${F} ${ARCHDIR}/`basename ${F}`.${DTT} 2> /dev/null
done


echo "End ${0}: `date`" | tee -a ${LOG}
date

return $?
