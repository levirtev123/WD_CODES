#----------------------------------------------------------
# Name: wd_db_stat_restart_control.ksh
# Description: To gather stats on restart_control table.
# Usage: wd_db_stat_restart_control.ksh
#

#!/bin/ksh
#-- Set up Sql connection for for RMSDAS in variable UP.
sqlplus -s $UP << EOF
   exec dbms_stats.gather_table_stats('WDPR','RESTART_CONTROL',cascade=>true, degree=>8); 
EOF
