#----------------------------------------------------------
# Name: wd_db_stat_fif_gl_cross_ref.ksh
# Description: To gather stats on WD_FIF_GL_CROSS_REF table.
# Usage: wd_db_stat_fif_gl_cross_ref.ksh
#

#!/bin/ksh
#-- Set up Sql connection for for RMSDAS in variable UP.
sqlplus -s $UP << EOF
   exec dbms_stats.gather_table_stats('WDPR','WD_FIF_GL_CROSS_REF',cascade=>true, degree=>8);
EOF
