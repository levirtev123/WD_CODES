#!/bin/ksh
#----------------------------------------------------------
# Name: wd_export_ISU_order_rpt.ksh
# Description: Extract weekly forecast for Oracle Cloud
# 
#
# Revision History:
#
#----------------------------------------------------------

File_Name=$1
Output_File_Path=$2
Export_Path=$3
echo "Output_File_Path=$Output_File_Path"
CUR_DATE=$(date +%Y%m%d%H%M%S)

sqlplus -s $UP << EOF >$Output_File_Path/$File_Name.csv
whenever sqlerror exit 1
set head off pages 0 lines 32676 feedb off tab off
select 'temp_po_id|temp_item_id|item_from_item|item_from_order|item_status|order_type|whse_nbr|store_nbr|order_qty|order_no|alloc_no|status|err_msg|run_date' from dual
union all
select 
temp_po_id || '|' || 
temp_item_id || '|' ||
im.item  || '|' ||
ol.item  || '|' ||
im.status || '|' ||
ico.order_type || '|' ||
whse_nbr || '|' ||
store_nbr || '|' ||
order_qty || '|' ||
ico.order_no || '|' ||
0 || '|' ||
case when oh.order_no is not null then 'Passed' when im.item is null then 'Skipped' else 'Error' end || '|' ||
case when oh.order_no is not null then 'No Error' when im.item is null then 'Item not created' else 'Not in cloud' end || '|' ||
to_char(sysdate, 'MM-DD-YYYY') 
from wd_ic_order ico
left outer join ordhead oh ON ico.order_no = oh.order_no
left outer join ordloc ol on oh.order_no = ol.order_no and ico.item = ol.item
left outer join item_master im ON ico.item = im.item;

EOF

chmod 777 $Output_File_Path/$File_Name.csv

exit $?