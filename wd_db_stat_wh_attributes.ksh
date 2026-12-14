#----------------------------------------------------------
# Name: wd_db_stat_wh_attributes.ksh
# Description: To gather stats on WD_WH_ATTRIBUTES table.
# Usage: wd_db_stat_wh_attributes.ksh
#

#!/bin/ksh
#-- Set up Sql connection for for RMSDAS in variable UP.
sqlplus -s $UP << EOF
   exec dbms_stats.gather_table_stats('WDPR','WD_WH_ATTRIBUTES',cascade=>true, degree=>8);
EOF
