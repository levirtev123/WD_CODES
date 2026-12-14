#!/bin/ksh
#----------------------------------------------------------
# Name: wd_Datascan_Snapshot_Schedule_update.ksh
# Description: Update/Insert WD_CODE_DETAIL Code Type DSOH Datascan Snapshot Schedule from User Provided File after Filtering Errors to Report
# Usage: wd_Datascan_Snapshot_Schedule_update.ksh Input_File_Path Ext_Tab_File_Path Ext_Tab_Logs_Path Error_File_Path Archive_File_Path
#
#  Example:
#   Input_File_Path="...interfaces/inbound/merch/DATASCAN_SNAPSHOT_SCHEDULE.txt"
#   Ext_Tab_File_Path="...interfaces/external/data/wd_datascan_snap_sched.txt"
#   Ext_Tab_Logs_Path="...interfaces/external/logs/wd_datascan_snap_sched"
#   Error_File_Path="...interfaces/outbound/email/wd_datascan_snap_sched_errors_<yyyymmddhh24miss>.csv"
#   Archive_File_Path="...interfaces/inbound/archive/merch/DATASCAN_SNAPSHOT_SCHEDULE_<yyyymmddhh24miss>.txt"
#
# Created By: Brian Stewart
# Revision History:
#   2018-01-31 - Brian Stewart - prepared for V16
#
#----------------------------------------------------------

if [ $# -ne 5 ]; then
  echo "ERROR: Incorrect number of Parameters"
  echo "USAGE: $0 Input_File_Path Ext_Tab_File_Path Ext_Tab_Logs_Path Error_File_Path Archive_File_Path"
  exit 1
else
  Input_File_Path=$1
  Ext_Tab_File_Path=$2
  Ext_Tab_Logs_Path=$3
  Error_File_Path=$4
  Archive_File_Path=$5
fi

echo "Input_File_Path=${Input_File_Path}"
echo "Ext_Tab_File_Path=${Ext_Tab_File_Path}"
echo "Ext_Tab_Logs_Path=${Ext_Tab_Logs_Path}"
echo "Error_File_Path=${Error_File_Path}"
echo "Archive_File_Path=${Archive_File_Path}"

err=0

echo Initializing Files to empty
touch ${Error_File_Path}                                                                         ## initialize the output error file as empty
cp ${Error_File_Path} ${Ext_Tab_File_Path}                                                       ## copy the empty output extract file to the external table file to make it empty
cp ${Error_File_Path} ${Ext_Tab_Logs_Path}.log                                                   ## copy the empty output extract file to the external table log file to make it empty
cp ${Error_File_Path} ${Ext_Tab_Logs_Path}.bad                                                   ## copy the empty output extract file to the external table bad file to make it empty
cp ${Error_File_Path} ${Ext_Tab_Logs_Path}.dsc                                                   ## copy the empty output extract file to the external table dsc file to make it empty

err=$?
if [ $err -ne 0 ]; then
    echo =====================================================================
    echo "ERROR: Initializing Files to empty FAILED - error code = $err"
    echo =====================================================================
    exit 1
fi

echo Copying ${Input_File_Path} to ${Ext_Tab_File_Path}                                          ## copy input file to external table file
cp ${Input_File_Path} ${Ext_Tab_File_Path}
err=$?
if [ $err -ne 0 ]; then
    echo =====================================================================
    echo "ERROR: Copying Input File to External Table File FAILED - error code = $err"
    echo =====================================================================
    exit 1
fi

echo Moving ${Input_File_Path} to ${Archive_File_Path}                                           ## move input file to archive directory
mv ${Input_File_Path} ${Archive_File_Path}
err=$?
if [ $err -ne 0 ]; then
    echo =====================================================================
    echo "ERROR: Moving Input File to Archive FAILED - error code = $err"
    echo =====================================================================
    exit 1
fi


sqlplus -s $UP << EOF1 >${Error_File_Path}

whenever sqlerror exit 1

set head off pages 0 lines 32676 feedb off tab off

SELECT           'CODE'
       || ',' || 'CODE CHECK'
       || ',' || 'GROUP_ID'
       || ',' || 'GROUP_ID CHECK'
       || ',' || 'STORE'
       || ',' || 'STORE CHECK'
       || ',' || 'SCHEDULE DATE-TIME'
       || ',' || 'SCHEDULE DATE-TIME CHECK'
       || ',' || 'DUPLICATE ROW CHECK'
       || ',' || 'PROCESS DATETIME'
  FROM dual
UNION ALL
SELECT           ckv.code
       || ',' || ckv.code_check
       || ',' || ckv.group_id
       || ',' || ckv.group_id_check
       || ',' || ckv.store
       || ',' || ckv.store_check
       || ',' || ckv.sched_datetime
       || ',' || ckv.sched_datetime_check
       || ',' || ckv.dup_row_check
       || ',' || ckv.process_datetime
  FROM (SELECT etv1.code code
              ,DECODE(etv1.code, NULL, 'CODE CANNOT BE NULL'
                     ,DECODE(etv2.row_count
                            ,NULL, 'CODE COUNT IS NULL'
                            ,1, DECODE(cdv1.code, NULL, 'OK', 'CODE ALREADY EXISTS FOR CODE TYPE=DSOH')
                            ,'DUPLICATE ROWS WITH SAME CODE')) code_check
              ,etv1.group_id group_id
              ,DECODE(etv1.group_id, NULL, 'GROUP_ID CANNOT BE NULL', 'OK') group_id_check
              ,etv1.store store
              ,DECODE(etv1.store, NULL, 'STORE CANNOT BE NULL'
                     ,DECODE(LTRIM(etv1.store, '0123456789')
                            ,NULL, DECODE(s.store, NULL, 'STORE NOT FOUND', 'OK')
                            ,'STORE NOT NUMERIC')) store_check
              ,etv1.sched_datetime sched_datetime
              ,DECODE(etv1.sched_datetime, NULL, 'SCHEDULE DATE-TIME CANNOT BE NULL'
                     ,DECODE(ISDATE(etv1.sched_datetime, 'YYYY-MM-DD-HH24:MI'), 'TRUE', 'OK', 'SCHEDULE DATE-TIME NOT VALID FOR FORMAT YYYY-MM-DD-HH24:MI')) sched_datetime_check
              ,DECODE(etv3.row_count
                     ,NULL, 'ROW COUNT IS NULL'
                     ,1, DECODE(cdv2.code_desc, NULL, 'OK', 'SAME STORE AND SCHEDULE DATE-TIME ALREADY EXISTS FOR CODE TYPE=DSOH')
                     ,'DUPLICATE ROWS FOR SAME STORE AND SCHEDULE DATE-TIME') dup_row_check
              ,TO_CHAR(SYSDATE, 'YYYY-MM-DD-HH24:MI:SS') process_datetime
          FROM (SELECT REGEXP_REPLACE(TRIM(et.code), '[^ -~]', '') code
                      ,REGEXP_REPLACE(TRIM(et.group_id), '[^ -~]', '') group_id
                      ,REGEXP_REPLACE(TRIM(et.store), '[^ -~]', '') store
                      ,REGEXP_REPLACE(TRIM(et.sched_datetime), '[^ -~]', '') sched_datetime
                      ,REGEXP_REPLACE(TRIM(et.store), '[^ -~]', '') || '|' || REGEXP_REPLACE(TRIM(et.sched_datetime), '[^ -~]', '') store_sched_datetime
                  FROM wd_datascan_snap_sched_ext_tab et) etv1
              ,store s
              ,(SELECT REGEXP_REPLACE(TRIM(cd.code), '[^ -~]', '') code FROM wd_code_detail cd WHERE cd.code_type = 'DSOH') cdv1
              ,(SELECT REGEXP_REPLACE(TRIM(cd.code_desc), '[^ -~]', '') code_desc FROM wd_code_detail cd WHERE cd.code_type = 'DSOH') cdv2
              ,(SELECT REGEXP_REPLACE(TRIM(et.code), '[^ -~]', '') code
                      ,COUNT(*) row_count
                  FROM wd_datascan_snap_sched_ext_tab et GROUP BY code) etv2
              ,(SELECT REGEXP_REPLACE(TRIM(et.store), '[^ -~]', '') store
                      ,REGEXP_REPLACE(TRIM(et.sched_datetime), '[^ -~]', '') sched_datetime
                      ,COUNT(*) row_count
                  FROM wd_datascan_snap_sched_ext_tab et GROUP BY store, sched_datetime) etv3
         WHERE s.store (+) = TO_NUMBER(DECODE(LTRIM(etv1.store, '0123456789'), NULL, etv1.store, '0'))
           AND cdv1.code (+) = etv1.code
           AND etv2.code (+) = etv1.code
           AND etv3.store (+) = etv1.store
           AND etv3.sched_datetime (+) = etv1.sched_datetime
           AND cdv2.code_desc (+) = etv1.store_sched_datetime
       ) ckv
 WHERE ckv.code_check != 'OK'
    OR ckv.group_id_check != 'OK'
    OR ckv.store_check != 'OK'
    OR ckv.sched_datetime_check != 'OK'
    OR ckv.dup_row_check != 'OK'
;

EOF1

fSize=`wc -c ${Ext_Tab_Logs_Path}.bad | awk '{print $1}'`
if [ ${fSize} -gt 0 ]; then
    echo " " >> ${Error_File_Path}
    echo " " >> ${Error_File_Path}
    echo " " >> ${Error_File_Path}
    echo "!!! ADDITIONAL REJECTED RECORDS WITH ERRORS: !!!" >> ${Error_File_Path}
    echo Concatentating Additional Rejected Records from External Table Bad File to ${Error_File_Path}
    cat ${Ext_Tab_Logs_Path}.bad >> ${Error_File_Path}
    echo " " >> ${Error_File_Path}
    echo "!!! LOG MESSAGES SHOWING ERRORS: !!!" >> ${Error_File_Path}
    echo Concatentating Error Messages from External Table Log File to ${Error_File_Path}
    grep KUP- ${Ext_Tab_Logs_Path}.log >> ${Error_File_Path}
    err=$?
    if [ $err -ne 0 ]; then
        echo =====================================================================
        echo "ERROR: Concatenating Additional Rejected Records from External Table Bad File to Error File FAILED - error code = $err"
        echo =====================================================================
        exit 1
    fi
fi


sqlplus -s $UP << EOF2

whenever sqlerror exit 1

set echo off feedback off verify off termout off lines 1000 pages 0 serveroutput on

DECLARE

BEGIN

MERGE INTO wd_code_detail dest
USING (
SELECT 'DSOH' code_type
      ,ckv.code code
      ,ckv.group_id || '|' || ckv.store || '|' || ckv.sched_datetime code_desc
  FROM (SELECT etv1.code code
              ,DECODE(etv1.code, NULL, 'CODE CANNOT BE NULL'
                     ,DECODE(etv2.row_count
                            ,NULL, 'CODE COUNT IS NULL'
                            ,1, DECODE(cdv1.code, NULL, 'OK', 'CODE ALREADY EXISTS FOR CODE TYPE=DSOH')
                            ,'DUPLICATE ROWS WITH SAME CODE')) code_check
              ,etv1.group_id group_id
              ,DECODE(etv1.group_id, NULL, 'GROUP_ID CANNOT BE NULL', 'OK') group_id_check
              ,etv1.store store
              ,DECODE(etv1.store, NULL, 'STORE CANNOT BE NULL'
                     ,DECODE(LTRIM(etv1.store, '0123456789')
                            ,NULL, DECODE(s.store, NULL, 'STORE NOT FOUND', 'OK')
                            ,'STORE NOT NUMERIC')) store_check
              ,etv1.sched_datetime sched_datetime
              ,DECODE(etv1.sched_datetime, NULL, 'SCHEDULE DATE-TIME CANNOT BE NULL'
                     ,DECODE(ISDATE(etv1.sched_datetime, 'YYYY-MM-DD-HH24:MI'), 'TRUE', 'OK', 'SCHEDULE DATE-TIME NOT VALID FOR FORMAT YYYY-MM-DD-HH24:MI')) sched_datetime_check
              ,DECODE(etv3.row_count
                     ,NULL, 'ROW COUNT IS NULL'
                     ,1, DECODE(cdv2.code_desc, NULL, 'OK', 'SAME STORE AND SCHEDULE DATE-TIME ALREADY EXISTS FOR CODE TYPE=DSOH')
                     ,'DUPLICATE ROWS FOR SAME STORE AND SCHEDULE DATE-TIME') dup_row_check
              ,TO_CHAR(SYSDATE, 'YYYY-MM-DD-HH24:MI:SS') process_datetime
          FROM (SELECT REGEXP_REPLACE(TRIM(et.code), '[^ -~]', '') code
                      ,REGEXP_REPLACE(TRIM(et.group_id), '[^ -~]', '') group_id
                      ,REGEXP_REPLACE(TRIM(et.store), '[^ -~]', '') store
                      ,REGEXP_REPLACE(TRIM(et.sched_datetime), '[^ -~]', '') sched_datetime
                      ,REGEXP_REPLACE(TRIM(et.store), '[^ -~]', '') || '|' || REGEXP_REPLACE(TRIM(et.sched_datetime), '[^ -~]', '') store_sched_datetime
                  FROM wd_datascan_snap_sched_ext_tab et) etv1
              ,store s
              ,(SELECT REGEXP_REPLACE(TRIM(cd.code), '[^ -~]', '') code FROM wd_code_detail cd WHERE cd.code_type = 'DSOH') cdv1
              ,(SELECT REGEXP_REPLACE(TRIM(cd.code_desc), '[^ -~]', '') code_desc FROM wd_code_detail cd WHERE cd.code_type = 'DSOH') cdv2
              ,(SELECT REGEXP_REPLACE(TRIM(et.code), '[^ -~]', '') code
                      ,COUNT(*) row_count
                  FROM wd_datascan_snap_sched_ext_tab et GROUP BY code) etv2
              ,(SELECT REGEXP_REPLACE(TRIM(et.store), '[^ -~]', '') store
                      ,REGEXP_REPLACE(TRIM(et.sched_datetime), '[^ -~]', '') sched_datetime
                      ,COUNT(*) row_count
                  FROM wd_datascan_snap_sched_ext_tab et GROUP BY store, sched_datetime) etv3
         WHERE s.store (+) = TO_NUMBER(DECODE(LTRIM(etv1.store, '0123456789'), NULL, etv1.store, '0'))
           AND cdv1.code (+) = etv1.code
           AND etv2.code (+) = etv1.code
           AND etv3.store (+) = etv1.store
           AND etv3.sched_datetime (+) = etv1.sched_datetime
           AND cdv2.code_desc (+) = etv1.store_sched_datetime
       ) ckv
 WHERE ckv.code_check = 'OK'
   AND ckv.group_id_check = 'OK'
   AND ckv.store_check = 'OK'
   AND ckv.sched_datetime_check = 'OK'
   AND ckv.dup_row_check = 'OK'
) src
   ON (dest.code_type = src.code_type
   AND dest.code      = src.code)
WHEN NOT MATCHED THEN
   INSERT (dest.code_type
          ,dest.code
          ,dest.code_desc
          ,dest.last_update_id
          ,dest.last_update_datetime)
   VALUES (src.code_type
          ,src.code
          ,src.code_desc
          ,'Datascan_Snapshot_Schedule_upd'
          ,sysdate)
;

dbms_output.put_line('WD_CODE_DETAIL CODE_TYPE=DSOH Rows Inserted=' || sql%rowcount);

COMMIT;

END;
/

EOF2

exit $?