#----------------------------------------------------------
# Name: wd_db_stat_rmsdas.ksh
# Description: To gather stats for rmsdas schema.
# Usage: wd_db_stat_rmsdas.ksh
#

#!/bin/ksh
#-- Set up Sql connection for for RMSDAS in variable UP.
sqlplus -s $UP << EOF
   exec dbms_stats.gather_schema_stats('RMSDAS',cascade=>true,degree=>16,options=> 'gather auto');
EOF
