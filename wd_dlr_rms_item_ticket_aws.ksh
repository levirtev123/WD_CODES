#!/bin/ksh
#----------------------------------------------------------
# Name: wd_dlr_rms_item_ticket_aws.ksh
# Description: Generate DLR ticket Files genrating
# Usage: wd_dlr_rms_item_ticket_aws.ksh DLR_ID Output_File_Path
#
#  Example:
#   DLR_ID=DLR
#   Output_File_Path=.../interfaces/outbound/wmsexternal/ticket_dlr_<yyyymmddhh24miss>.txt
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

CHK=`sqlplus -s $UP << EOF1

    whenever sqlerror exit 1
  set head off pages 0 feedback off tab off
  SET SERVEROUTPUT ON
  SET TRIMSPOOL ON
SPOOL $2;
 DECLARE

  t_found          BOOLEAN;
 t_item           item_ticket.item%TYPE;
 t_ticket_type    item_ticket.ticket_type_id%TYPE;

CURSOR get_item_ticket_cur IS
SELECT item
  FROM item_ticket
 WHERE TRUNC(last_update_datetime) = TRUNC(SYSDATE) - 1;

CURSOR get_ticket_type_cur(l_item  item_ticket.item%TYPE) IS
SELECT to_char(item) item,ticket_type_id
  FROM item_ticket
  WHERE item = l_item
 --and ticket_type_id=l_ticket_type
 AND rownum < 2
ORDER BY item,rowid;

BEGIN

--t_error_loc := 'when updating';
FOR i IN  get_item_ticket_cur
LOOP
   OPEN get_ticket_type_cur(i.item);
   FETCH get_ticket_type_cur
    INTO t_item,t_ticket_type;
    t_found := get_ticket_type_cur%FOUND;
   CLOSE get_ticket_type_cur;
   IF t_found then
   dbms_output.put_line(t_item||','||t_ticket_type);
end if;
END LOOP;

--COMMIT;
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
