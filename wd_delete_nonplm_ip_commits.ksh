#------------------------------------------------------------------
# Name: wd_delete_nonplm_ip_commits.ksh
# Description: Remove items not from PLM from the WD_PLM_IP_COMMIT_QTY table 
#-------------------------------------------------------------------

#!/bin/ksh

#usage
usage()
{
    printf "Usage: ${0}\n"
    exit 1
}

#main

if [[ $# -ne 0 ]]
then
    usage
    exit 1
fi

sqlplus -s $UP <<EOF
    WHENEVER SQLERROR EXIT 1
    SET HEAD OFF PAGES 0 LINES 32676 FEEDB OFF SERVEROUTPUT ON SIZE 200000

BEGIN

DELETE
FROM WD_PLM_IP_COMMIT_QTY
WHERE ITEM NOT IN (SELECT PLM_ITEM 
                    FROM WD_PLM_ITEM_DETAILS_INT);

DBMS_OUTPUT.put_line(SQL%ROWCOUNT || ' not needed item commits deleted.');

COMMIT;

EXCEPTION
   WHEN OTHERS THEN
   ROLLBACK;
END;
/
EXIT;
EOF
exit $?
