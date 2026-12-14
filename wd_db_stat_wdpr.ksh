#----------------------------------------------------------
# Name: wd_db_stat_wdpr.ksh
# Description: To gather stats for wdpr schema.
# Usage: wd_db_stat_wdpr.ksh
#

#!/bin/ksh
#-- Set up Sql connection for for RMSDAS in variable UP.
sqlplus -s $UP << EOF
   exec dbms_stats.gather_schema_stats('WDPR',cascade=>true,degree=>16,options=> 'gather auto');
EOF
