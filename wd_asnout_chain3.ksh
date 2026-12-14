#----------------------------------------------------------
# Name:        ASNOutCre
# Created By:  ARASG001
# Description: This script will generate Shipment confirmation message for Chain3 WH to WH transfers.
# Parameters:  Location List
# Revision History:

#!/bin/ksh
# wd_asnout_chain3.ksh

#usage

LOC_LIST_ID = $1;

sqlplus -s $UP << EOF

whenever sqlerror exit 1
DECLARE
   CURSOR sel_rec IS
        (SELECT TSF_NO, FROM_LOC, TO_LOC FROM TSFHEAD WHERE FROM_LOC_TYPE='W' AND TO_LOC_TYPE='W' AND STATUS='P'
       AND FROM_LOC IN (SELECT LOCATION FROM LOC_LIST_DETAIL WHERE LOC_LIST = $1) AND TO_LOC IN (SELECT LOCATION FROM LOC_LIST_DETAIL WHERE LOC_LIST = $1));

    error_in_api EXCEPTION;
    l_error_message VARCHAR2(2000);
BEGIN
   FOR i in sel_rec
   LOOP
   IF wd_api_asnout_sql.asnoutcre(l_error_message, i.from_loc, i.to_loc, i.tsf_no) IS NOT NULL THEN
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