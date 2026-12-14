#----------------------------------------------------------
# Name: wd_db_stat_rmsdas_wh.ksh
# Description: To gather stats on WH table.
# Usage: wd_db_stat_rmsdas_wh.ksh
#

#!/bin/ksh
#-- Set up Sql connection for for RMSDAS in variable UP.
sqlplus -s $UP << EOF
   exec dbms_stats.gather_table_stats('RMSDAS','WH',cascade=>true, degree=>8);
EOF
