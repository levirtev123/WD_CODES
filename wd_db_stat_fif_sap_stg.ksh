#----------------------------------------------------------
# Name: wd_db_stat_fif_sap_stg.ksh
# Description: To gather stats on WD_FIF_SAP_STG table.
# Usage: wd_db_stat_fif_sap_stg.ksh
#

#!/bin/ksh
#-- Set up Sql connection for for RMSDAS in variable UP.
sqlplus -s $UP << EOF
   exec dbms_stats.gather_table_stats('WDPR','WD_FIF_SAP_STG', cascade=>true, degree=>16);
EOF
