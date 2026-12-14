#----------------------------------------------------------
# Name:        AppointCre
# Created By: ARASG001
# Description: This script will create appointments for WH to WH transfers for Chain3.
# Parameters:  Location List
# Revision History:
#

#!/bin/ksh
# wd_appointcre_chain3.ksh

#usage
LOC_LIST_ID = $1;

sqlplus -s $UP << EOF

whenever sqlerror exit 1
DECLARE
   CURSOR sel_rec IS
(SELECT DISTINCT TH.TSF_NO, TH.FROM_LOC, TH.TO_LOC,SH.BOL_NO FROM TSFHEAD TH, SHIPMENT SH, SHIPSKU SK
WHERE TH.TSF_NO=SK.DISTRO_NO
AND SH.SHIPMENT=SK.SHIPMENT
AND TH.STATUS='S' AND TH.FROM_LOC_TYPE='W'
         AND TH.TO_LOC_TYPE='W'
AND TH.FROM_LOC IN (SELECT LOCATION FROM LOC_LIST_DETAIL WHERE LOC_LIST = $1) AND TH.TO_LOC IN (SELECT LOCATION FROM LOC_LIST_DETAIL WHERE LOC_LIST = $1));

    error_in_api EXCEPTION;
	 l_error_message VARCHAR2(2000);
BEGIN
   FOR i in sel_rec
   LOOP
   IF wd_api_appointment_sql.appointcre(l_error_message, i.from_loc, i.tsf_no, i.bol_no) IS NOT NULL THEN
                dbms_output.put_line(l_error_message);
                NULL;
            END IF;

            IF l_error_message IS NOT NULL THEN
                RAISE error_in_api;
            END IF;
   END LOOP;
EXCEPTION
    WHEN error_in_api THEN
        dbms_output.put_line('Error in API: ' || l_error_message);
    WHEN OTHERS THEN
        l_error_message := TO_CHAR(sqlcode)
                           || ' - '
                           || sqlerrm;
        ROLLBACK;
END;
/

EOF

exit $?