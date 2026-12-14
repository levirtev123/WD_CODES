#!/bin/ksh
#----------------------------------------------------------
# Name: wd_edidlord.ksh
# Description: Create EDI 850 PO File for OLIVER and Kleinschmidt
# Usage: wd_edidlord.ksh Output_File_Path Read_Updt_Mode Exclude_Type OLIVER_or_KS EDI_Header_ID EDI_Sender_ID
#
#  Example:
#   Output_File_Path=.../interfaces/outbound/kleinschmidt/SIMBA_EDI850_KS_<yyyymmddhh24miss>.txt
#   Read_Updt_Mode=UPDT
#   Exclude_Type=DONOTSEND
#   OLIVER_or_KS=KS
#   EDI_Header_ID=WDW
#   EDI_Sender_ID=MERCHT
#
# Revision History:
#   2018-05-30 - Brian Stewart - prepared for V16
#
#----------------------------------------------------------

if [ $# -ne 6 ]; then
  echo "ERROR: Incorrect number of Parameters"
  echo "USAGE: $0 Output_File_Path Read_Updt_Mode Exclude_Type OLIVER_or_KS EDI_Header_ID EDI_Sender_ID"
  exit 1
else
  Output_File_Path=$1
  Read_Updt_Mode=$2
  Exclude_Type=$3
  OLIVER_or_KS=$4
  EDI_Header_ID=$5
  EDI_Sender_ID=$6
fi

echo "Output_File_Path=${Output_File_Path}"
echo "Read_Updt_Mode=${Read_Updt_Mode}"
echo "Exclude_Type=${Exclude_Type}"
echo "OLIVER_or_KS=${OLIVER_or_KS}"
echo "EDI_Header_ID=${EDI_Header_ID}"
echo "EDI_Sender_ID=${EDI_Sender_ID}"

err=0

sqlplus -s $UP << EOF1

whenever sqlerror exit 1

set head off pages 0 lines 32676 feedb off tab off

UPDATE restart_program_status
   SET program_status = 'ready for start'
 WHERE program_name = 'wd_edidlord';
 
COMMIT;

EOF1

err=$?
if [ ${err} -ne 0 ]; then
  echo =====================================================================
  echo "ERROR: Update restart_program_status FAILED - error code = ${err}"
  echo =====================================================================
  exit 1
fi

$MMHOME/wdpr/proc/bin/wd_edidlord $UP ${Output_File_Path} ${Read_Updt_Mode} ${Exclude_Type} ${OLIVER_or_KS} ${EDI_Header_ID} ${EDI_Sender_ID}

err=$?
if [ $err -ne 0 ]; then
  echo =====================================================================
  echo "ERROR: Running $MMHOME/wdpr/proc/bin/wd_edidlord FAILED - error code = $err"
  echo =====================================================================
  exit 1
fi


sqlplus -s $UP << EOF2

whenever sqlerror exit 1

set head off pages 0 lines 32676 feedb off tab off

SELECT 'INT_CNTL: CODE_TYPE=SYSO, CODE=KOPO, FROM (OLD) INTERVAL DATETIME=' || cd.code_desc
  FROM wd_code_detail cd
 WHERE cd.code_type = 'SYSO'
   AND cd.code = 'KOPO'
;

EOF2

if [[ "${Read_Updt_Mode}" = "UPDT" ]]; then
   `sqlplus -s $UP << EOF3
     
    whenever sqlerror exit 1

    set head off pages 0 lines 32676 feedb off tab off

    UPDATE wd_code_detail cd
       SET code_desc = TO_CHAR(sysdate, 'YYYYMMDDHH24MISS')
          ,last_update_datetime = sysdate
          ,last_update_id = 'wd_edidlord'
     WHERE cd.code_type = 'SYSO'
       AND cd.code = 'KOPO'
    ;`
fi

err=$?
if [ $err -ne 0 ]; then
  echo =====================================================================
  echo "ERROR: UPDATE wd_code_detail SQL FAILED for code_type SYSO and code KOPO - error code = $err"
  echo =====================================================================
  exit 1
fi


sqlplus -s $UP << EOF4

whenever sqlerror exit 1

set head off pages 0 lines 32676 feedb off tab off

SELECT 'INT_CNTL: CODE_TYPE=SYSO, CODE=KOPO,   TO (NEW) INTERVAL DATETIME=' || cd.code_desc
  FROM wd_code_detail cd
 WHERE cd.code_type = 'SYSO'
   AND cd.code = 'KOPO'
;

EOF4


totNbrRecs=$(wc -l  ${Output_File_Path} | awk '{print $1}')
echo "totNbrRecs=${totNbrRecs}"
if [ ${totNbrRecs} -gt 2 ]; then
  chmod 775 ${Output_File_Path}
else
  if [[ "${OLIVER_or_KS}" = "OLIVER" ]]; then
    echo "Empty or Header only file - Removing ${Output_File_Path}"
    rm ${Output_File_Path}
  else
    chmod 775 ${Output_File_Path}
  fi
fi

err=$?
if [ ${err} -ne 0 ]; then
  echo =====================================================================
  echo "ERROR: Chmod/Remove Output File FAILED - error code = ${err}"
  echo =====================================================================
  exit 1
fi

exit $?