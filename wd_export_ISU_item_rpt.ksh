#!/bin/ksh
#----------------------------------------------------------
# Name: wd_export_ISU_item_rpt.ksh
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
select 'Ref Nbr|parent_grp_cd|temp_item_id|item|item_parent|status_flag|run_date|err_msg' as line from dual
union all
select line from (select DISTINCT
ic.ref_nbr || '|' ||
ic.parent_grp_cd || '|' ||
ic.temp_item_id || '|' ||
ic.item || '|' ||
ic.item_parent || '|' ||
case 
 when (im.item is null or cie.item is not null) and ic.item is not null then 'Error' 
 when ic.item is null and ic.preval_status = 'P' then 'Error' 
 when upc_error.item is not null then 'Error'
when ic.preval_status in ('P', 'C') then 'Passed'
else 'Error' end  || '|' ||
to_char(sysdate, 'MM-DD-YYYY') || '|' ||
case  when (icr.ref_nbr is not null and icr.temp_item_id is not null) then icr.err  
       when im.item is not null and im.status = 'W' then 'Item created with errors status is worksheet' 
       when cie.item is not null then (case when cie.error_msg = '@0INV_ITEM' then 'Invalid Item See RMS GUI for Error Details' else cie.error_msg end)                                                
       when im.item is null and ic.item is not null then 'Item not in cloud'
                   when upc_error.item is not null then 'UPC item failed to create '||upc_error.error_msg||'                '||upc_error.upc
       when im.item is null and ic.item is null and ic.preval_status = 'P' then 'Error found in ISU failed to create item due to other item failures'
       else 'No Error' end  as line, 
ic.ref_nbr, ic.parent_grp_cd
from wd_ic_item ic
left outer join wd_ic_error icr ON ic.ref_nbr = icr.ref_nbr and ic.temp_item_id = icr.temp_item_id and ic.parent_grp_cd = icr.parent_grp_cd
left outer join item_master im ON ic.item = im.item
left outer join (select item, error_msg from coresvc_item_err where error_type = 'E' and item || error_seq in (select item || min(error_seq) as error_seq from coresvc_item_err where error_type = 'E' group by item)) cie ON ic.item = cie.item
left outer join (select wi.item,cie.error_msg,cie.item upc from wd_ic_item wi,coresvc_item_err cie
where wi.article_nbr=cie.item
and cie.error_type='E'
and cie.item || error_seq in (select item || min(error_seq) as error_seq from coresvc_item_err where error_type = 'E' group by item)) upc_error ON ic.item = upc_error.item
order by ic.ref_nbr, ic.parent_grp_cd);

EOF

chmod 777 $Output_File_Path/$File_Name.csv

exit $?