#----------------------------------------------------------
# Name:        ITEM LOC DEACTIVATION. 
# Description: This script will deletete the discontinued ones.
# Parameters:  Output File Path Name
# Revision History:
# 
#!/bin/ksh
# wd_item_loc_delete_the_discontinued_ones.ksh

#usage
CURSOR_SIZE_VAR=$1
SLEEP_VAR=$2
echo $UP

sqlplus -s $UP << EOF
select sysdate from dual;

/
EOF

exit $?

