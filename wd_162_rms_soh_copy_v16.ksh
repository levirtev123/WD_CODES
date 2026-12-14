#----------------------------------------------------------
# Name: wd_162_rms_soh_copy_v16.ksh
# Description: Copy ITEM_LOC_SOH table to be used for 162 report
#
# Parameters: none
# Output: standard logging.
# Notes:
# Revision History:
#----------------------------------------------------------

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

BEGIN

EXECUTE IMMEDIATE 'DROP TABLE WD_162_ITEM_LOC_SOH_COPY';

EXECUTE IMMEDIATE 'CREATE TABLE WDPR.WD_162_ITEM_LOC_SOH_COPY AS SELECT * FROM ITEM_LOC_SOH';

END;
/
EXIT;
EOF
exit $?
