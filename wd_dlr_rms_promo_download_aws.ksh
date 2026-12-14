#!/bin/ksh
#----------------------------------------------------------
# Name: wd_dlr_rms_promo_download_aws.ksh
# Description: Generate DLR Files for PROMO
# Usage: wd_dlr_rms_promo_download_aws.ksh  DLR_ID Output_File_Path
#
#  Example:
#   DLR_ID=PROMO
#   Output_File_Path=.../interfaces/outbound/wmsexternal/wd_dlr_promo_<yyyymmddhh24miss>.txt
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
  PROMO)
   `sqlplus -s $UP << EOF1 >>${Output_File_Path}

    whenever sqlerror exit 1

    set head off pages 0 lines 32676 feedb off tab off
     select 'ORDER_NO'||','||'STATUS'||','||'PROMOTION'||','||'DESCRIPTION' FROM DUAL
   UNION ALL
    select oh.order_no||','||oh.status||','||oh.promotion||','||PE.DESCRIPTION
 from ordhead oh, rpm_promo pe
 where oh.promotion is not null
   and oh.promotion = pe.promo_id
    ;`
    ;;
    *)
    echo =====================================================================
    echo "ERROR: DLR_ID ${DLR_ID} is not valid - Valid Values are PROMO"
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

