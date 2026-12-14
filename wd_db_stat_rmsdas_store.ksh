#----------------------------------------------------------
# Name: wd_db_stat_rmsdas_store.ksh
# Description: To gather stats on STORE table.
# Usage: wd_db_stat_rmsdas_store.ksh
#

#!/bin/ksh
#-- Set up Sql connection for for RMSDAS in variable UP.
sqlplus -s $UP << EOF
   exec dbms_stats.gather_table_stats('RMSDAS','STORE',cascade=>true, degree=>8); 
EOF
