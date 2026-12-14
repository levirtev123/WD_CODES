#!/bin/ksh
trap "kill -15 0; exit 15" 1 2 3 15

PROGRAM=`basename $0`

## logfile..
logfile=`date '+%b_%d'`".log"
LOG="$MMHOME/log"

## Error log...
ERR=$MMHOME/error/err.${PROGRAM}.`date +'%b_%d'`

echo "START: $PROGRAM: `date`" | tee -a ${LOG}/${logfile}
##################################################################################################################################
###
###  Name        : wd_DSI_Item_Created.ksh
###  Author      : Vittal Setlur
###  Date        : 25 March, 2012
###  Description : This script parses out item numbers from the DSI IP item-created file (ex: ParksUpload120301_1633_DET.csv) 
###                and updates the "CREATED_IN_IP" filed on WDPR.WD_ECOM_ITEM_STYLE table with today's date;
###  Restart     : This program can be restarted - just rerun job.
###
###  Changes     : 28-MAR-12: Removed SQLPLUS output to "out" file which was used for testing
###                           Removed WDPR user/pass that was hardcoded for testing purposes.
###                           Added Sqlplus env defn. 
###                           echo error msg to error-log in case of SqlPlus error...
###                           Added another update of WD_ECOM_IP_ITEM_ATTRIB.OFFER_EFFECTIVE_DATE field.
###                           Added a for loop so multiple input files can be processed.
###                11-APR-12: Modified script to handle EMPTY files.
###  Brian Kimbel  25-APR-18: Updated for v16
##################################################################################################################################

USAGE="\n USAGE: \n
              $PROGRAM <InFile> <archive_path> \n\n
              ###################################################################### \n
              InFile            = Input item-created File prefix with full path (ex: /opt/apps/datastg/LATEST/interfaces/inbound/dsi/ParksUpload ) \n
              Archive-path      = Archive file path without the trailing slash (/)(ex: /opt/apps/datastg/LATEST/interfaces/inbound/archive/dsi ) \n
              #######################################################################\n \n "
if [ $# -ne 2 ]
then
   echo Number of input parameters: $#
   echo -e $USAGE
   exit
fi

## Get external work directory path...
(
 sqlplus -s ${UP} <<-ENDSQL
 SET HEADING OFF FEEDBACK OFF VERIFY OFF SHOWMODE OFF
 SET PAGESIZE 0 LINESIZE 550 SQLPROMPT "" ECHO OFF TERMOUT OFF
 select directory_path from dba_directories where directory_name = 'WD_INTERFACE_WORK';
 QUIT;
ENDSQL
) | read WORK

ARCHDIR="${2}"

for InFile in `ls -1 ${1}*.csv 2>&1`
do
    DTS=`date +"%Y%m%d_%H%M%S`

    ## parse out filenames..
    INFILE=`basename ${InFile}`

    export InFile
    export SqlFile="${WORK}/${INFILE%.*}.sql"

    ## check if input file exists...
    if [ ! -s ${InFile} ]
    then
       echo "No ${InFile} File to process or it is empty"
       mv -f ${InFile} ${ARCHDIR}/${INFILE}.${DTS} >/dev/null 2>&1
    else
       ## ======================================================================================================
       /usr/bin/perl -w <<-'__ENDOFPERL__'

       ## get date and reformat it...
       my ($sec,$min,$hour,$mday,$mon,$year,$wday,$yday,$isdst) = localtime(time) ;
       $DT = sprintf("%4d%02d%02d%02d%02d%02d", $year+1900,$mon+1,$mday,$hour,$min,$sec);

       # print "DEBUG: Input filename: $ENV{InFile}\n" ;
       # print "DEBUG: Input SQLfile:  $ENV{SqlFile}\n" ;

       open INPUT_FILE, "<", "$ENV{InFile}" or die "Cannot open $ENV{InFile} file - $!" ;
       open SQLFILE, ">", "$ENV{SqlFile}" or die "Cannot open $ENV{SqlFile} file - $!" ;

       ## Add SQLPlus lines...
       print SQLFILE "SET SERVEROUTPUT ON FEEDBACK OFF ECHO OFF SHOWMODE OFF DEFINE OFF\n" ;
       print SQLFILE "whenever sqlerror exit sql.sqlcode rollback\n" ;

       while (<INPUT_FILE>)
       {
         # print "DEBUG: $_\n" ;
         if ($_ !~ m/,Dept,Class #,/i)
         {
            ## split out the record by comma and assign to a 2D array...
            my @InputFileArr =  split(/,/, $_) ;
            # print "DEBUG: ".$InputFileArr[7]."\n" ;
     
            print SQLFILE "Update wdpr.WD_ECOM_ITEM_STYLE set created_in_ip = to_date('${DT}', 'YYYYMMDDHH24MISS') where item = '$InputFileArr[7]';\n" ;
            print SQLFILE "Update wdpr.WD_ECOM_IP_ITEM_ATTRIB set offer_effective_date = to_date('${DT}', 'YYYYMMDDHH24MISS') where item = '$InputFileArr[7]';\n" ;
         }
       }
  
       ## add commit and exit lines to sql file...
       print SQLFILE "COMMIT;\n" ;
       print SQLFILE "exit;\n" ;
  
__ENDOFPERL__
       ## ======================================================================================================

       ## check if SQL file is created...
       if [ ! -s ${SqlFile} ]
       then
          echo "No ${SqlFile} file was produced - Appworx log should reveal issue"
          exit 1
       fi

       SqlErr=`sqlplus -s -l ${UP} @${SqlFile}` 2>&1

       ## check if there are any errors or ORA- error msg...
       SqlErrCnt=`echo ${SqlErr} | egrep -ic "ERROR|ORA-"` 2>&1

       if [ ${SqlErrCnt} -ne 0 ]
       then
          echo "Error while executing file in SQLplus - check error-log: ${ERR}...."
          echo "`date`:--> "${SqlErr} | tee -a ${ERR}
          exit 1
       else
          echo "Script completed successfully and processed ${InFile} file.."
          rm -f ${SqlFile} 2>&1
          mv -f ${InFile} ${ARCHDIR}/${INFILE}.${DTS} >/dev/null 2>&1
       fi

       sleep 1
    fi
done

echo "END: $PROGRAM ran successfully: `date`" | tee -a ${LOG}/${logfile}
