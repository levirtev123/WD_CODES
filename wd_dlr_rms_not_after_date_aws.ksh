#!/bin/ksh
#----------------------------------------------------------
# Name: wd_dlr_rms_not_after_date_aws.ksh
# Description: Generate DLR File for Transfers
# Usage: wd_dlr_rms_not_after_date_aws.ksh  DLR_ID Output_File_Path 
#
#  Example:
#   DLR_ID=DLR
#   Output_File_Path=.../interfaces/outbound/wmsexternal/wd_dlr_pna_<yyyymmddhh24miss>.txt
#
# Revision History:
#
#
#----------------------------------------------------------

if [ $# -ne 4 ]; then
  echo "ERROR: Incorrect number of Parameters"
  echo "USAGE: $0 DLR_ID DAYS_TO_ADD LOC_LIST Output_File_Path"
  exit 1
else
  DLR_ID=$1
  DAYS_TO_ADD=$2
  LOC_LIST=$3 
  Output_File_Path=$4
fi

echo "DLR_ID=${DLR_ID}"
echo "DAYS_TO_ADD =${DAYS_TO_ADD}"
echo "LOC_LIST =${LOC_LIST}"
echo "Output_File_Path=${Output_File_Path}"

err=0

CHK=`sqlplus -s $UP << EOF1

    whenever sqlerror exit 1
  set head off pages 0 feedb off tab off
  SET SERVEROUTPUT ON
  SET TRIMSPOOL ON
SPOOL $4;
 DECLARE

L_NUMBER_TRANSFERS_UPDATED  NUMBER :=0;
L_NOT_AFTER_DATE date;
c_tsf tsfhead.tsf_no%TYPE;

CURSOR c_transfers
        IS
     SELECT tsf_no from tsfhead
         WHERE approval_date = (select vdate -1 from period) AND
                   from_loc_type = 'W' AND
               to_loc in (select location from loc_list_detail where loc_list = $LOC_LIST)      ;


BEGIN
OPEN c_transfers;
LOOP
FETCH c_transfers INTO c_tsf;
EXIT WHEN c_transfers%notfound;
END LOOP;
CLOSE c_transfers;

SELECT COUNT(*) into L_NUMBER_TRANSFERS_UPDATED
    from (      select * from tsfhead
                                where approval_date = (select vdate -1 from period) and
                                      from_loc_type = 'W' AND
                                      to_loc in (select location from loc_list_detail where loc_list = $LOC_LIST)                 );

select vdate -1 +$DAYS_TO_ADD  into L_NOT_AFTER_DATE from period;
DBMS_OUTPUT.put_line(c_tsf ||','|| L_NOT_AFTER_DATE);
end;
/
SPOOL OFF;
EOF1`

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

