#----------------------------------------------------------
# Name: wd_db_stat_rmsdas_item_master.ksh
# Description: To gather stats on ITEM_MASTER table.
# Usage: wd_db_stat_rmsdas_item_master.ksh
#

#!/bin/ksh
#-- Set up Sql connection for for RMSDAS in variable UP.
sqlplus -s $UP << EOF
   exec dbms_stats.gather_table_stats('RMSDAS','ITEM_MASTER',cascade=>true, degree=>8);
EOF
