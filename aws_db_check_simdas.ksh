#----------------------------------------------------------
# Name: aws_db_check_simdas.ksh
# Description: To test db connectivity for SIMDAS for WDSIM
# Usage: aws_db_check_simdas.ksh
#


#!/bin/ksh
#UP=WDSIM/m1sDwApNQRyz#MnVg9bD@SIMDASI
UP=WDSIM/DopR8wM0521#iD3sY@SIMDASP
echo $UP
sqlplus -s $UP << EOF
  set head off pages 0 lines 32676 feedb off serveroutput on size 200000
   select * from WD_GG_MON_PARAMS;
EOF

