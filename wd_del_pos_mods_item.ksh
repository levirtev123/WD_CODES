#----------------------------------------------------------
# Name: wd_del_pos_mods_item.ksh
# Description: Delete records from POS_MODS table before RTP file generation
# Usage: wd_del_pos_mods_item.ksh
#
#!/bin/ksh
#-- Set up Sql connection for for RMSDAS in variable UP.

sqlplus -s $UP << EOF

DELETE POS_MODS WHERE store NOT IN (SELECT location FROM loc_list_detail WHERE loc_list='130001') 
   AND  trunc(POS_MODS_DATETIME) =trunc(SYSDATE - 1) AND last_update_id IN ('uil','wiamh'); 
	  
COMMIT;
EOF

sqlplus -s $UP << EOF2

DELETE POS_MODS WHERE store IN (SELECT location FROM loc_list_detail WHERE loc_list='15') 
   AND  trunc(POS_MODS_DATETIME) =trunc(SYSDATE - 1) AND last_update_id IN ('ila') AND tran_type='25'; 
	  
COMMIT;
EOF2


sqlplus -s $UP << EOF3

whenever sqlerror exit 1

set echo off feedback off verify off termout off lines 1000 pages 0 serveroutput on

var err_status NUMBER

DECLARE
CURSOR c_get_rec is 
SELECT DISTINCT '1'AS "TRAN_TYPE", rpc.ITEM, '' AS REF_ITEM, il.LOC AS "STORE", SYSTIMESTAMP AS "LAST_UPDATE_DATETIME", 'WD_POSREFRESH'AS LAST_UPDATE_ID, SYSTIMESTAMP AS POS_MODS_DATETIME
FROM RMSDAS.RPM_PRICE_CHANGE rpc 
INNER JOIN item_loc il ON rpc.item=il.item AND trunc(il.CREATE_DATETIME)='11-MAY-19' AND Trunc(status_update_date)='11-MAY-2019' AND il.LOC IN (SELECT location FROM loc_list_detail WHERE loc_list='15')
WHERE (trunc(il.CREATE_DATETIME)= trunc(SYSDATE)-1 or (trunc(il.create_datetime)<'27-Sep-2019' AND trunc(rpc.APPROVAL_DATE)= trunc(SYSDATE)-1)) AND rpc.zone_id='2043'
UNION ALL 
SELECT DISTINCT '1'AS "TRAN_TYPE", pm.ITEM, '' AS REF_ITEM, il.LOC AS "STORE", SYSTIMESTAMP AS "LAST_UPDATE_DATETIME", 'WD_POSREFRESH'AS LAST_UPDATE_ID, SYSTIMESTAMP AS POS_MODS_DATETIME
FROM wdpr.POS_MODS pm
INNER JOIN item_loc il ON pm.item=il.item AND pm.store=il.loc AND trunc(il.CREATE_DATETIME)='11-MAY-19' AND Trunc(il.status_update_date)='11-MAY-2019'
WHERE pm.STORE IN (SELECT location FROM loc_list_detail WHERE loc_list='15')
AND trunc(pm.LAST_UPDATE_DATETIME)= trunc(SYSDATE)-1
AND pm.last_update_id IN ('ila','ila_ref') AND tran_type='25';


BEGIN
   FOR I in c_get_rec
   LOOP
      insert into pos_mods (tran_type,item,ref_item,store,last_update_datetime,last_update_id,pos_mods_datetime)
      values (i.tran_type,i.item,i.ref_item,i.store,sysdate,i.last_update_id,sysdate);
   END LOOP;
   commit;
EXCEPTION
   WHEN OTHERS THEN
   dbms_output.put_line('Error is' ||SQLERRM);  
END;
/

EOF3

