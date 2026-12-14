#----------------------------------------------------------
# Name:        Cubiscan Item Dimensions Upload
# Description: Injects RIB messages from WDPR WD_ITEM_DIMS_EXT_TAB into cloud RIB to update ITEM_SUPP_COUNTRY_DIM table
# Parameters:  Output File Path Name
# Output:      Comma delimited extract of item_loc records
# Revision History:
# 

#!/bin/ksh
# wd_cubiscan_dim_upload.ksh

#usage

sqlplus -s $UP << EOF
set serveroutput on size unlimited

var prog_status number
exec :prog_status := 0;

whenever sqlerror exit 1

DECLARE

 L_error_message         VARCHAR2(32767);
 L_message               VARCHAR2(32767);
 PROGRAM_ERROR    EXCEPTION;
 ERROR_IN_API      EXCEPTION;

CURSOR C_NEW_DIMS IS
select
 im.item
,isr.supplier
,isc.origin_country_id
,substr(im.PACK_TYPE, instr(im.PACK_TYPE, '::') + 2) AS dim_object
,NULL AS tare_weight
,NULL AS tare_type
,UPPER(DIM_UNIT) AS lwh_uom
,im.length
,im.width
,im.height
,NULL AS liquid_volume
,NULL AS liquid_volume_uom
,NULL AS stat_cube
,UPPER(WEIGHT_UNIT) AS weight_uom
,im.weight
,im.weight AS net_weight
,im.presentation_method
from WD_ITEM_DIMS_EXT_TAB im
inner join ITEM_MASTER i on im.item = i.item
inner join item_supplier isr ON im.item = isr.Item
inner join item_supp_country isc on isr.item = isc.item and isr.supplier = isc.supplier
where im.item NOT IN (SELECT DISTINCT ITEM FROM ITEM_SUPP_COUNTRY_DIM)
and i.ITEM_LEVEL = i.TRAN_LEVEL;

CURSOR C_MOD_DIMS IS
select
 im.item
,isr.supplier
,isc.origin_country_id
,substr(im.PACK_TYPE, instr(im.PACK_TYPE, '::') + 2) AS dim_object
,NULL AS tare_weight
,NULL AS tare_type
,UPPER(DIM_UNIT) AS lwh_uom
,im.length
,im.width
,im.height
,NULL AS liquid_volume
,NULL AS liquid_volume_uom
,NULL AS stat_cube
,UPPER(WEIGHT_UNIT) AS weight_uom
,im.weight
,im.weight AS net_weight
,im.presentation_method
from WD_ITEM_DIMS_EXT_TAB im
inner join ITEM_MASTER i on im.item = i.item
inner join item_supplier isr ON im.item = isr.Item
inner join item_supp_country isc on isr.item = isc.item and isr.supplier = isc.supplier
where im.item IN (SELECT DISTINCT ITEM FROM ITEM_SUPP_COUNTRY_DIM)
and i.ITEM_LEVEL = i.TRAN_LEVEL;


BEGIN

for recnd in C_NEW_DIMS LOOP

   L_message := wd_api_item_dim_sql.ISCD_CRE(L_error_message
                                             ,recnd.item
                                             --
                                             ,recnd.supplier
                                             --
                                             ,recnd.origin_country_id
                                             --
                                             ,recnd.dim_object
                                             ,recnd.tare_weight
                                             ,recnd.tare_type
                                             ,recnd.lwh_uom
                                             ,recnd.length
                                             ,recnd.width
                                             ,recnd.height
                                             ,recnd.liquid_volume
                                             ,recnd.liquid_volume_uom
                                             ,recnd.stat_cube
                                             ,recnd.weight_uom
                                             ,recnd.weight
                                             ,recnd.net_weight
                                             ,recnd.presentation_method);
                                             
    if L_error_message IS NOT NULL then
      RAISE ERROR_IN_API;
    end if;
    
    dbms_output.put_line('L_message ' || L_message);
    
end LOOP;
    --        
     COMMIT;
     
for recnd in C_MOD_DIMS LOOP

   L_message := wd_api_item_dim_sql.ISCD_UPD(L_error_message
                                             ,recnd.item
                                             --
                                             ,recnd.supplier
                                             --
                                             ,recnd.origin_country_id
                                             --
                                             ,recnd.dim_object
                                             ,recnd.tare_weight
                                             ,recnd.tare_type
                                             ,recnd.lwh_uom
                                             ,recnd.length
                                             ,recnd.width
                                             ,recnd.height
                                             ,recnd.liquid_volume
                                             ,recnd.liquid_volume_uom
                                             ,recnd.stat_cube
                                             ,recnd.weight_uom
                                             ,recnd.weight
                                             ,recnd.net_weight
                                             ,recnd.presentation_method);
                                             
    if L_error_message IS NOT NULL then
      RAISE ERROR_IN_API;
    end if;
    
    dbms_output.put_line('L_message ' || L_message);
    
end LOOP;

COMMIT;

EXCEPTION
      
   when ERROR_IN_API then
      dbms_output.put_line('Error in API: ' || L_error_message);
	  :prog_status := 1;

END;
/
EXIT :prog_status;

EOF

exit $?