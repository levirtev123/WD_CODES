#!/bin/ksh
#----------------------------------------------------------
# Name: wd_dlr_rms_uda_sync_aws.ksh
# Description: Generate UDA out of sync
# Usage: wd_dlr_rms_uda_sync_aws.ksh DLR_ID Output_File_Path
#
#  Example:
#   
#   Output_File_Path=.../interfaces/outbound/wmsexternal/wd_dlr_uda_<yyyymmddhh24miss>.txt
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

case ${DLR_ID} in
  DLR_UDA)
   `sqlplus -s $UP << EOF1 >>${Output_File_Path}
     
    whenever sqlerror exit 1

    set head off pages 0 lines 32676 feedb off tab off
   

SELECT UDA_ID FROM UDA
  ;`
  ;;

 DLR_UDA_ITEM_LOV)
    `sqlplus -s $UP << EOF2 >>${Output_File_Path}

     whenever sqlerror exit 1

     set pause off
set echo off
set heading off
set trim on
set trimspool on
set pages 999
set feedback off
SET LONGCHUNKSIZE 999999
SET LONG 2000000000
SET PAGESIZE 0
SET LINESIZE 1000

select 'item'||','||'uda_id'||','||'uda_value'
        from dual
UNION ALL
SELECT item||','||
         uda_id||','||
         uda_value
            FROM uda_item_lov uil
            WHERE
            exists
                (SELECT 1
                FROM item_master
                WHERE item_level = tran_level AND status = 'A' and item =uil.item)
    ;`
    ;;
    *)
    echo =====================================================================
    echo "ERROR: DLR_ID ${DLR_ID} is not valid - Valid Values are DLR_UDA DLR_UDA_ITEM_LOV)"
    echo "USAGE: $0 DLR_ID Output_File_Path"
    echo =====================================================================
    exit 1
    ;;
esac

err=$?
if [ $err -ne 0 ]; then
  echo =====================================================================
  echo "ERROR: DLR SQL FAILED for DLR ID ${DLR_ID} - error code = $err"
  echo =====================================================================
  exit 1
fi

chmod 775 ${Output_File_Path}

err=$?
if [ ${err} -ne 0 ]; then
  echo =====================================================================
  echo "ERROR: Chmod Output File FAILED - error code = ${err}"
  echo =====================================================================
  exit 1
fi

exit $?
