#----------------------------------------------------------
# Name:        aws_db_check
# Description: This script will check DB connectivity.
# Parameters:  NA
# Revision History: NA , created on Mar 03 2024
#
#!/bin/ksh
# aws_db_check.ksh

#usage
echo $UP
sqlplus -s $UP << EOF
select sysdate from dual;
select vdate from period;
EOF
exit $?
