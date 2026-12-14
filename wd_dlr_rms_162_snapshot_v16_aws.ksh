#!/bin/ksh
#----------------------------------------------------------
# Name: wd_dlr_rms_162_snapshot_v16_aws.ksh
# Description: Generate DLR 162report
# Usage: wd_dlr_rms_162_snapshot_v16_aws.ksh DLR_ID Output_File_Path
#
#  Example:
#   DLR_ID=DLR
#   Output_File_Path=.../interfaces/outbound/wmsexternal/162_report_dlr_<yyyymmddhh24miss>.txt
#
# Revision History:
# 
#
#----------------------------------------------------------

if [ $# -ne 2 ]; then
  echo "ERROR: Incorrect number of Parameters"
  echo "USAGE: $0 DLR_ID Output_File_Path"
  exit 1
else
  DLR_ID=$1
  Output_File_Path=$2
   fi

echo "DLR_ID=${DLR_ID}"
echo "Output_File_Path=${Output_File_Path}"

err=0

sqlplus -s $UP << EOF > $Output_File_Path

set pause off
set echo off
set heading off
set trim on
set trimspool on
set pages 999
set feedback off
SET LONGCHUNKSIZE 999999
SET PAGESIZE 0
SET LINESIZE 500

SELECT soh.ITEM||'|'||
im.ITEM_DESC||'|'||
soh.LOC||'|'||
il.UNIT_RETAIL||'|'||
ils.AV_COST||'|'||
soh.SOH||'|'||
soh.IN_TRANSIT_QTY
FROM (
    SELECT   ils.ITEM,
             100 LOC,
             SUM (ils.STOCK_ON_HAND) SOH,
             SUM (ils.in_transit_qty) AS IN_TRANSIT_QTY
    FROM WD_162_ITEM_LOC_SOH_COPY ils
    WHERE   ils.LOC_TYPE = 'W'
        AND ils.LOC IN (998)
    GROUP BY   ils.ITEM, 100) soh
INNER JOIN ITEM_MASTER im ON im.ITEM = soh.ITEM
INNER JOIN ITEM_LOC il ON im.ITEM = il.ITEM AND il.LOC IN (998)
INNER JOIN WD_162_ITEM_LOC_SOH_COPY ils ON il.ITEM = ils.ITEM AND ils.LOC IN (998);

EOF

totNbrRecs=$(wc -l  ${Output_File_Path} | awk '{print $1}')
echo "totNbrRecs=${totNbrRecs}"
if [ ${totNbrRecs} -gt 0 ]; then
  chmod 775 ${Output_File_Path}
else
  echo "Empty file - Removing ${Output_File_Path}"
  rm ${Output_File_Path}
fi

err=$?
if [ $err -ne 0 ]; then
  echo =====================================================================
  echo "ERROR: DLR SQL FAILED for DLR ID ${DLR_ID} - error code = $err"
  echo =====================================================================
  exit 1
fi

exit $?

