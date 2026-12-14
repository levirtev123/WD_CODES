#!/bin/ksh
#----------------------------------------------------------
# 
#----------------------------------------------------------

#main

cd /opt/apps/datastg/PROD/interfaces/inbound/sales_rtp

if [[ -e posupld_ ]]
then
  mv posupld_ /opt/apps/datastg/PROD/interfaces/inbound/bad_posupld/posupld_$(date +%F%H%M%S)
fi 
