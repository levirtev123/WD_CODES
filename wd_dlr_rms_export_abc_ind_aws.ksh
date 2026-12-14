#!/bin/ksh
#----------------------------------------------------------
# Name: wd_dlr_rms_export_abc_ind_aws.ksh
# Description: Generate DLR Files for ABC Velocity Indicator
# Usage: wd_dlr_rms_export_abc_ind_aws.ksh DLR_ID Output_File_Path
#
#  Example:
#
#   Output_File_Path=.../interfaces/outbound/wmsexternal/wd_dlr_abc_ind_<yyyymmddhh24miss>.txt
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
  ABC_IND1)
   `sqlplus -s $UP << EOF1 >>${Output_File_Path}

    whenever sqlerror exit 1

    set head off pages 0 lines 32676 feedb off tab off

SELECT ITEM FROM UDA_ITEM_LOV WHERE UDA_ID = 2102
     ;`
    ;;
  ABC_IND2)
   `sqlplus -s $UP << EOF2 >>${Output_File_Path}

    whenever sqlerror exit 1

    set head off pages 0 lines 32676 feedb off tab off
      SELECT 'ITEM'||','||'SERVICE_LEVEL_CODE' FROM DUAL
        UNION ALL
        SELECT fr.ITEM||','|| fr.SERVICE_LEVEL_CODE
    FROM WD_FILL_RATE fr
    WHERE fr.ITEM NOT IN (SELECT ITEM FROM UDA_ITEM_LOV WHERE UDA_ID = 2102)
        AND fr.LOC = 998
        AND fr.SERVICE_LEVEL_CODE IS NOT NULL
    ;`
    ;;

    *)
    echo =====================================================================
    echo "ERROR: DLR_ID ${DLR_ID} is not valid - Valid Values are ABC_IND1 ABC_IND2"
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

