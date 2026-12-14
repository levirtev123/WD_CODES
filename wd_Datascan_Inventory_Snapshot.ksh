#!/bin/ksh
#----------------------------------------------------------
# Name: wd_Datascan_Inventory_Snapshot.ksh
# Description: Extract Datascan Inventory Snapshot based on Datascan Snapshot Schedule from Code Type DSOH after filtering errors and Selecting by Group ID
# Usage: wd_Datascan_Inventory_Snapshot.ksh Output_File_Path Ext_Tab_File_Path Ext_Tab_Logs_Path Error_File_Path Archive_File_Path Group_ID
#
#  Example:
#   Output_File_Path=...interfaces/outbound/datascan/SIMBA_Datascan_Inv_Snapshot_WDPR_WDW_<yyyymmddhh24miss>.txt
#   Ext_Tab_File_Path=...interfaces/external/data/wd_datascan_snap_sched.txt
#   Ext_Tab_Logs_Path=...interfaces/external/logs/wd_datascan_snap_sched
#   Error_File_Path=...interfaces/outbound/email/wd_datascan_snap_sched_errors_WDPR_WDW_<yyyymmddhh24miss>.csv
#   Archive_File_Path=...interfaces/outbound/archive/datascan/wd_datascan_snap_sched_WDPR_WDW_<yyyymmddhh24miss>.txt
#   Group_ID="EC"
#
# Created By: Brian Stewart
# Revision History:
#   2018-01-03 - Brian Stewart - prepared for V16
#
#----------------------------------------------------------

if [ $# -ne 6 ]; then
  echo "ERROR: Incorrect number of Parameters"
  echo "USAGE: $0 Output_File_Path Ext_Tab_File_Path Ext_Tab_Logs_Path Error_File_Path Archive_File_Path Group_ID"
  exit 1
else
  Output_File_Path=$1
  Ext_Tab_File_Path=$2
  Ext_Tab_Logs_Path=$3
  Error_File_Path=$4
  Archive_File_Path=$5
  Group_ID=$6
fi

echo "Output_File_Path=${Output_File_Path}"
echo "Ext_Tab_File_Path=${Ext_Tab_File_Path}"
echo "Ext_Tab_Logs_Path=${Ext_Tab_Logs_Path}"
echo "Error_File_Path=${Error_File_Path}"
echo "Archive_File_Path=${Archive_File_Path}"
echo "Group_ID=${Group_ID}"

err=0

echo Initializing Files to empty
touch ${Error_File_Path}                                                                         ## initialize the output error file as empty
touch ${Output_File_Path}                                                                        ## initialize the output extract file as empty
cp ${Output_File_Path} ${Ext_Tab_File_Path}                                                      ## copy the empty output extract file to the external table file to make it empty
cp ${Output_File_Path} ${Ext_Tab_Logs_Path}.log                                                  ## copy the empty output extract file to the external table log file to make it empty
cp ${Output_File_Path} ${Ext_Tab_Logs_Path}.bad                                                  ## copy the empty output extract file to the external table bad file to make it empty
cp ${Output_File_Path} ${Ext_Tab_Logs_Path}.dsc                                                  ## copy the empty output extract file to the external table dsc file to make it empty

err=$?
if [ $err -ne 0 ]; then
    echo =====================================================================
    echo "ERROR: Initializing Files to empty FAILED - error code = $err"
    echo =====================================================================
    exit 1
fi


sqlplus -s $UP << EOF1 >${Error_File_Path}

whenever sqlerror exit 1
set head off pages 0 lines 32676 feedb off tab off

SELECT           'CODE'
       || ',' || 'GROUP_ID'
       || ',' || 'GROUP_ID CHECK'
       || ',' || 'STORE'
       || ',' || 'STORE CHECK'
       || ',' || 'SCHEDULE DATE-TIME'
       || ',' || 'SCHEDULE DATE-TIME CHECK'
  FROM dual
UNION ALL
SELECT           ckv.code
       || ',' || ckv.group_id
       || ',' || ckv.group_id_check
       || ',' || ckv.store
       || ',' || ckv.store_check
       || ',' || ckv.sched_datetime
       || ',' || ckv.sched_datetime_check
  FROM (SELECT cdv1.code code
              ,cdv1.group_id group_id
              ,DECODE(cdv1.group_id, NULL, 'GROUP_ID CANNOT BE NULL', 'OK') group_id_check
              ,cdv1.store store
              ,DECODE(cdv1.store, NULL, 'STORE CANNOT BE NULL'
                     ,DECODE(LTRIM(cdv1.store, '0123456789')
                            ,NULL, DECODE(s.store, NULL, 'STORE NOT FOUND', 'OK')
                            ,'STORE NOT NUMERIC')) store_check
              ,cdv1.sched_datetime sched_datetime
              ,DECODE(cdv1.sched_datetime, NULL, 'SCHEDULE DATE-TIME CANNOT BE NULL'
                     ,DECODE(ISDATE(cdv1.sched_datetime, 'YYYY-MM-DD-HH24:MI'), 'TRUE', 'OK', 'SCHEDULE DATE-TIME NOT VALID FOR FORMAT YYYY-MM-DD-HH24:MI')) sched_datetime_check
          FROM (SELECT REGEXP_REPLACE(TRIM(cd.code), '[^ -~]', '') code
                      ,REGEXP_REPLACE(TRIM(SUBSTR(cd.code_desc, 1, INSTR(cd.code_desc,'|',1,1) - 1)), '[^ -~]', '') group_id
                      ,REGEXP_REPLACE(TRIM(SUBSTR(cd.code_desc, INSTR(cd.code_desc,'|',1,1) + 1, INSTR(cd.code_desc,'|',1,2) - INSTR(cd.code_desc,'|',1,1) - 1)), '[^ -~]', '') store
                      ,REGEXP_REPLACE(TRIM(SUBSTR(cd.code_desc, INSTR(cd.code_desc,'|',1,2) + 1)), '[^ -~]', '') sched_datetime
                  FROM wd_code_detail cd
                 WHERE cd.code_type = 'DSOH') cdv1
              ,store s
         WHERE s.store (+) = TO_NUMBER(DECODE(LTRIM(cdv1.store, '0123456789'), NULL, cdv1.store, '0'))
       ) ckv
 WHERE ckv.store_check != 'OK'
   AND ckv.group_id_check != 'OK'
    OR ckv.sched_datetime_check != 'OK'
;

EOF1

totNbrRecs=$(wc -l  ${Error_File_Path} | awk '{print $1}')
echo "Error_File_Path totNbrRecs=${totNbrRecs}"
if [ ${totNbrRecs} -gt 1 ]; then
  chmod 775 ${Error_File_Path}
else
  echo "Header only file - Removing ${Error_File_Path}"
  rm ${Error_File_Path}
fi

err=$?
if [ ${err} -ne 0 ]; then
  echo =====================================================================
  echo "ERROR: Chmod/Remove Output File FAILED - error code = ${err}"
  echo =====================================================================
  exit 1
fi


sqlplus -s $UP << EOF2 >${Ext_Tab_File_Path}

whenever sqlerror exit 1

set head off pages 0 lines 32676 feedb off tab off

SELECT           ckv.code
       || '|' || ckv.group_id
       || '|' || ckv.store
       || '|' || ckv.sched_datetime
  FROM (SELECT cdv1.code code
              ,cdv1.group_id group_id
              ,DECODE(cdv1.group_id, NULL, 'GROUP_ID CANNOT BE NULL', 'OK') group_id_check
              ,cdv1.store store
              ,DECODE(cdv1.store, NULL, 'STORE CANNOT BE NULL'
                     ,DECODE(LTRIM(cdv1.store, '0123456789')
                            ,NULL, DECODE(s.store, NULL, 'STORE NOT FOUND', 'OK')
                            ,'STORE NOT NUMERIC')) store_check
              ,cdv1.sched_datetime sched_datetime
              ,DECODE(cdv1.sched_datetime, NULL, 'SCHEDULE DATE-TIME CANNOT BE NULL'
                     ,DECODE(ISDATE(cdv1.sched_datetime, 'YYYY-MM-DD-HH24:MI'), 'TRUE', 'OK', 'SCHEDULE DATE-TIME NOT VALID FOR FORMAT YYYY-MM-DD-HH24:MI')) sched_datetime_check
          FROM (SELECT REGEXP_REPLACE(TRIM(cd.code), '[^ -~]', '') code
                      ,REGEXP_REPLACE(TRIM(SUBSTR(cd.code_desc, 1, INSTR(cd.code_desc,'|',1,1) - 1)), '[^ -~]', '') group_id
                      ,REGEXP_REPLACE(TRIM(SUBSTR(cd.code_desc, INSTR(cd.code_desc,'|',1,1) + 1, INSTR(cd.code_desc,'|',1,2) - INSTR(cd.code_desc,'|',1,1) - 1)), '[^ -~]', '') store
                      ,REGEXP_REPLACE(TRIM(SUBSTR(cd.code_desc, INSTR(cd.code_desc,'|',1,2) + 1)), '[^ -~]', '') sched_datetime
                  FROM wd_code_detail cd
                 WHERE cd.code_type = 'DSOH') cdv1
              ,store s
         WHERE s.store (+) = TO_NUMBER(DECODE(LTRIM(cdv1.store, '0123456789'), NULL, cdv1.store, '0'))
       ) ckv
 WHERE ckv.store_check = 'OK'
   AND ckv.group_id_check = 'OK'
   AND ckv.sched_datetime_check = 'OK'
ORDER BY ckv.store
        ,ckv.sched_datetime
;

EOF2


sqlplus -s $UP << EOF3 >${Output_File_Path}

whenever sqlerror exit 1

set head off pages 0 lines 32676 feedb off tab off

SELECT           exv.loc
       || '|' || exv.item
       || '|' || exv.selling_unit_retail
       || '|' || exv.stock_on_hand
       || '|' || exv.extended_retail_var_threshold
       || '|' || exv.unit_variance_threshold
  FROM (SELECT il.loc
              ,il.item
              ,il.selling_unit_retail
              ,DECODE(SIGN(ils.stock_on_hand), -1, 0, ils.stock_on_hand) stock_on_hand
              ,cdv1.extended_retail_var_threshold
              ,FLOOR(ABS((cdv1.extended_retail_var_threshold * 0.25) / DECODE(ils.av_cost, 0, 1, ils.av_cost))) unit_variance_threshold
         FROM item_loc il
             ,item_loc_soh ils
             ,(SELECT TO_NUMBER(cd.code_desc) extended_retail_var_threshold
                 FROM wd_code_detail cd
                WHERE cd.code_type = 'DINV'
                  AND cd.code = 'XRTLVR') cdv1
             ,(SELECT REGEXP_REPLACE(TRIM(et.group_id), '[^ -~]', '') group_id
                     ,TO_NUMBER(REGEXP_REPLACE(TRIM(et.store), '[^ -~]', '')) store
                     ,TO_DATE(REGEXP_REPLACE(TRIM(et.sched_datetime), '[^ -~]', ''), 'YYYY-MM-DD-HH24:MI') sched_datetime
                 FROM wd_datascan_snap_sched_ext_tab et
             GROUP BY REGEXP_REPLACE(TRIM(et.group_id), '[^ -~]', '')
                     ,TO_NUMBER(REGEXP_REPLACE(TRIM(et.store), '[^ -~]', ''))
                     ,TO_DATE(REGEXP_REPLACE(TRIM(et.sched_datetime), '[^ -~]', ''), 'YYYY-MM-DD-HH24:MI')
             ORDER BY REGEXP_REPLACE(TRIM(et.group_id), '[^ -~]', '')
                     ,TO_NUMBER(REGEXP_REPLACE(TRIM(et.store), '[^ -~]', ''))
                     ,TO_DATE(REGEXP_REPLACE(TRIM(et.sched_datetime), '[^ -~]', ''), 'YYYY-MM-DD-HH24:MI')) etv1
        WHERE ils.item = il.item
          AND ils.loc = il.loc
          AND etv1.store = il.loc
          AND etv1.sched_datetime BETWEEN (SYSDATE - (1/(24 * 60) * 15)) AND (SYSDATE + (1/(24 * 60) * 15))
          AND etv1.group_id = '${Group_ID}'
        ) exv
ORDER BY exv.loc
        ,exv.item
;

EOF3

totNbrRecs=$(wc -l  ${Output_File_Path} | awk '{print $1}')
echo "Output_File_Path totNbrRecs=${totNbrRecs}"
if [ ${totNbrRecs} -gt 0 ]; then
  chmod 775 ${Output_File_Path}
  err=$?
  if [ ${err} -ne 0 ]; then
    echo =====================================================================
    echo "ERROR: Chmod Output File FAILED - error code = ${err}"
    echo =====================================================================
    exit 1
  fi
  cp ${Ext_Tab_File_Path} ${Archive_File_Path}
  chmod 775 ${Archive_File_Path}
  err=$?
  if [ $err -ne 0 ]; then
      echo =====================================================================
      echo "ERROR: Copy/Chmod to Archive FAILED - error code = ${err}"
      echo =====================================================================
      exit 1
  fi
else
  echo "Empty file - Removing ${Output_File_Path}"
  rm ${Output_File_Path}
  err=$?
  if [ ${err} -ne 0 ]; then
    echo =====================================================================
    echo "ERROR: Remove Output File FAILED - error code = ${err}"
    echo =====================================================================
    exit 1
  fi
fi


sqlplus -s $UP << EOF4

whenever sqlerror exit 1

set echo off feedback off verify off termout off lines 1000 pages 0 serveroutput on

DECLARE

BEGIN

DELETE FROM wd_code_detail cd
 WHERE cd.code_type = 'DSOH'
   AND cd.code IN (SELECT REGEXP_REPLACE(TRIM(et.code), '[^ -~]', '') code
                     FROM wd_datascan_snap_sched_ext_tab et
                    WHERE TO_DATE(REGEXP_REPLACE(TRIM(et.sched_datetime), '[^ -~]', ''), 'YYYY-MM-DD-HH24:MI')
                  BETWEEN (SYSDATE - (1/(24 * 60) * 15)) AND (SYSDATE + (1/(24 * 60) * 15))
                      AND REGEXP_REPLACE(TRIM(et.group_id), '[^ -~]', '') = '${Group_ID}')
;

dbms_output.put_line('WD_CODE_DETAIL CODE_TYPE=DSOH Rows Deleted=' || sql%rowcount);

COMMIT;

END;
/

EOF4

exit $?
