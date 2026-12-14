#!/bin/ksh
#----------------------------------------------------------
# Name: wd_dlr_rms_item_retail_aws.ksh
# Description: Generate DLR Files for PRICE_DAY,PRICE_LATER_DAY and PRICE_UPDATE
# Usage: wd_dlr_rms_item_retail_aws.ksh DLR_ID Output_File_Path
#
#  Example:
#   Edocs_ID=EDOCS_SUPPLIER
#   Output_File_Path=.../interfaces/outbound/wmsexternal/wd_dlr_retail_day_<yyyymmddhh24miss>.txt
#
# Revision History:
#   2023-02-28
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
  PRICE_DAY)
   `sqlplus -s $UP << EOF1 >>${Output_File_Path}

    whenever sqlerror exit 1

    set head off pages 0 lines 32676 feedb off tab off

SELECT 'ITEM'||','||'SELLING_RETAIL'||','||'ACTION_DATE' FROM DUAL
UNION ALL
select item||','||
selling_retail||','||
action_date
from rpm_future_retail
where action_date = (select vdate from period)
and location = 998
    ;`
    ;;
  PRICE_LATER_DAY)
   `sqlplus -s $UP << EOF2 >>${Output_File_Path}

    whenever sqlerror exit 1

    set head off pages 0 lines 32676 feedb off tab off
      SELECT 'ITEM'||','||'SELLING_RETAIL'||','||'ACTION_DATE' FROM DUAL
UNION ALL
select item||','||
selling_retail||','||
action_date
from rpm_future_retail
where action_date > (select vdate from period)
and  action_date < (select vdate +28 from period)
and location = 998
and item||action_date IN (select item||min(action_date)
                          from rpm_future_retail
                          where action_date > (select vdate from period)--need to change vdate only
                            and  action_date < (select vdate + 28 from period)
                            and location = 998
                          group by item)
    ;`
    ;;
  PRICE_UPDATE)
   `sqlplus -s $UP << EOF3 >>${Output_File_Path}

    whenever sqlerror exit 1

    set head off pages 0 lines 32676 feedb off tab off
      SELECT 'ITEM'||','||'UNIT_RETAIL' FROM DUAL
                                                  UNION ALL
                          select il.ITEM||','|| il.UNIT_RETAIL
from item_loc_au ila
inner join item_loc il ON ila.loc = il.loc and ila.item = il.item
where trunc(ila.modify_date) = (select vdate - 1 from period)
and ila.loc = 998
and ila.new_unit_retail <> ila.old_unit_retail
    ;`
    ;;
    *)
    echo =====================================================================
    echo "ERROR: DLR_ID ${DLR_ID} is not valid - Valid Values are PRICE_DAY PRICE_LATER_DAY PRICE_UPDATE"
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
