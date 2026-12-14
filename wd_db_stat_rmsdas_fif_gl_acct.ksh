#----------------------------------------------------------
# Name: wd_db_stat_rmsdas_fif_gl_acct.ksh
# Description: To gather stats on FIF_GL_ACCT table.
# Usage: wd_db_stat_rmsdas_fif_gl_acct.ksh
#

#!/bin/ksh
#-- Set up Sql connection for for RMSDAS in variable UP.
sqlplus -s $UP << EOF
   exec dbms_stats.gather_table_stats('RMSDAS','FIF_GL_ACCT',cascade=>true, degree=>8); 
EOF
