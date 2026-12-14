#----------------------------------------------------------
# Name: wd_DSI_Item.ksh
# Description: Extract Item Data for DSI Interface
# Parameters: Output_File_Path, Location(s), Interface_Control_Code
# Output: Item Data Extract File
# Created By: Brian Stewart
# Revision History:
#
###  Brian Kimbel  25-APR-18: Updated for v16; not sure this is still in use, could not find outout files or reference in AppWorx
#----------------------------------------------------------

#!/bin/ksh
# wd_DSI_Item.ksh

#main
if [ $# -ne 3 ]
then
    printf "Usage: ${0} Output_File_Path Location(s) Interface_Control_Code\n"
    printf "Example: ${0} /opt/apps/datastg/LATEST/interfaces/outbound/dsi/filename Interface_Control_Code\n"
    exit 1
fi

sqlplus -s ${UP} << EOF >$1

whenever sqlerror exit 1

set head off pages 0 lines 32676 feedb off tab off

SELECT           dv.selling_channel
       || ',' || dv.TDS_dept
	   || ',' || dv.TDS_dept_name
	   || ',' || dv.item_creation_flag
	   || ',' || dv.new_carryover_ind
	   || ',' || dv.item
	   || ',' || dv.item_desc
	   || ',' || dv.TDS_class_subclass
	   || ',' || dv.TDS_style_no
	   || ',' || dv.vendor_style_no
	   || ',' || dv.TDS_color
	   || ',' || dv.TDS_size
	   || ',' || dv.origin_country_id
	   || ',' || dv.TDS_character
	   || ',' || dv.unit_cost
	   || ',' || dv.unit_retail
	   || ',' || dv.case_pack
	   || ',' || dv.inner_pack
	   || ',' || dv.key_category
	   || ',' || dv.coordinate_code
	   || ',' || dv.vendor_name
	   || ',' || dv.TDS_class
	   || ',' || dv.TDS_class_name
	   || ',' || dv.TDS_subclass
	   || ',' || dv.TDS_subclass_name
	   || ',' || dv.TDS_16_digit_item
	   || ',' || dv.TDS_13_digit_item
	   || ',' || dv.TDS_20_digit_item
	   || ',' || dv.TDS_vendor
	   || ',' || dv.item_parent
       || ',' || dv.item_parent_desc
	   || ',' || dv.ref_item
	   || ',' || dv.color_code
	   || ',' || dv.size_code
	   || ',' || dv.character_code
	   || ',' || dv.SAP_issue_code
	   || ',' || dv.TDS_Canadian_retail
	   || ',' || dv.DLR_retail
	   || ',' || dv.TDS_carton_name
	   || ',' || dv.TDS_carton_type
	   || ',' || dv.TDS_carton_weight
	   || ',' || dv.TDS_carton_height
	   || ',' || dv.TDS_carton_length
	   || ',' || dv.TDS_carton_width
	   || ',' || dv.domestic_import_ind
	   || ',' || dv.gender_type
	   || ',' || dv.promo_code
	   || ',' || dv.developed_by
	   || ',' || dv.ticket_type
	   || ',' || dv.ticket_code
	   || ',' || dv.target_age_group
	   || ',' || dv.target_age_code
	   || ',' || dv.location_specific
	   || ',' || dv.offer_effective_date
	   || ',' || dv.SO_control
	   || ',' || dv.drop_ship
	   || ',' || dv.item_ship_alone
	   || ',' || dv.special_handling
	   || ',' || dv.SH_code
	   || ',' || dv.suppress_BO_card
	   || ',' || dv.upsell_text
	   || ',' || dv.LS_class
	   || ',' || dv.user_field_1
	   || ',' || dv.user_field_2
  FROM (SELECT '8' selling_channel
              ,'75' TDS_dept
			  ,'ECOM Parks' TDS_dept_name
			  ,NULL item_creation_flag
			  ,NULL new_carryover_ind
			  ,im.item
			  ,TRANSLATE(im.item_desc,',',' ') item_desc
			  ,NULL TDS_class_subclass
			  ,NULL TDS_style_no
			  ,isp.vpn vendor_style_no
			  ,NULL TDS_color
			  ,NULL TDS_size
			  ,isc.origin_country_id
			  ,NULL TDS_character
			  ,ils.unit_cost
			  ,il.unit_retail
			  ,DECODE(isc.supp_pack_size, NULL, 1, 0, 1, isc.supp_pack_size) case_pack
              ,DECODE(isc.inner_pack_size, NULL, 1, 0, 1, isc.inner_pack_size) inner_pack
			  ,NULL key_category
			  ,NULL coordinate_code
			  ,TRANSLATE(sp.sup_name,',',' ') vendor_name
			  ,NULL TDS_class
			  ,NULL TDS_class_name
			  ,NULL TDS_subclass
			  ,NULL TDS_subclass_name
			  ,NULL TDS_16_digit_item
			  ,NULL TDS_13_digit_item
			  ,NULL TDS_20_digit_item
			  ,NULL TDS_vendor
			  ,im.item_parent
			  ,TRANSLATE(im_parent.item_desc,',',' ') item_parent_desc
			  ,im_ref.item ref_item
              ,DECODE(di1.diff_type, 'COLR', di1.diff_id,
			   DECODE(di2.diff_type, 'COLR', di2.diff_id,
			   DECODE(di3.diff_type, 'COLR', di3.diff_id,
			   DECODE(di4.diff_type, 'COLR', di4.diff_id,NULL)))) color_code
			  ,DECODE(di1.diff_type, 'SIZE', di1.diff_id,
			   DECODE(di2.diff_type, 'SIZE', di2.diff_id,
			   DECODE(di3.diff_type, 'SIZE', di3.diff_id,
			   DECODE(di4.diff_type, 'SIZE', di4.diff_id,NULL)))) size_code
              ,uil_11.uda_value character_code
			  ,NVL(wia.issue_no, wia.material_no) SAP_issue_code
			  ,NULL TDS_Canadian_retail
			  ,NULL DLR_retail
			  ,NULL TDS_carton_name
			  ,NULL TDS_carton_type
			  ,NULL TDS_carton_weight
			  ,NULL TDS_carton_height
			  ,NULL TDS_carton_length
			  ,NULL TDS_carton_width
			  ,DECODE(isc.origin_country_id, 'US', 'D', 'I') domestic_import_ind
			  ,'Unisex' gender_type
			  ,'ECM' promo_code
			  ,'P' developed_by
			  ,'Standard' ticket_type
			  ,'S' ticket_code
			  ,'Kids 6-12' target_age_group
			  ,'K6-12' target_age_code
			  ,'X' location_specific
			  ,TO_CHAR(sysdate, 'YYYYMMDD') offer_effective_date
			  ,'3' SO_control
			  ,'N' drop_ship
			  ,NULL item_ship_alone
			  ,'N' special_handling
			  ,NULL SH_code
			  ,'N' suppress_BO_card
			  ,NULL upsell_text
			  ,NULL LS_class
			  ,NULL user_field_1
			  ,NULL user_field_2
          FROM item_master im
		      ,item_master im_parent
			  ,item_master im_ref
			  ,item_loc il
			  ,item_loc_soh ils
			  ,item_supplier isp
			  ,item_supp_country isc
			  ,sups sp
			  ,diff_ids di1
			  ,diff_ids di2
			  ,diff_ids di3
			  ,diff_ids di4
			  ,uda_item_lov uil_11
			  ,wd_item_attributes wia
	     WHERE im.item_level = im.tran_level
		   AND im_parent.item (+) = im.item_parent
		   AND im_ref.item_parent (+) = im.item
		   AND im_ref.primary_ref_item_ind (+) = 'Y'
		   AND il.item = im.item
		   AND il.loc IN ($2) 
		   AND il.create_datetime > (SELECT TO_DATE(cd.code_desc, 'YYYYMMDDHH24MISS')
                                       FROM code_detail cd
                                      WHERE cd.code_type = 'SYSO'
                                        AND cd.code = '$3')
		   AND ils.item = il.item
		   AND ils.loc = il.loc
		   AND isp.item = im.item
           AND isp.primary_supp_ind = 'Y'
           AND isc.item = isp.item
		   AND isc.supplier = isp.supplier
		   AND isc.primary_country_ind = 'Y'
		   AND sp.supplier (+) = isp.supplier
		   AND wia.item (+) = im.item
		   AND di1.diff_id (+) = im.diff_1
		   AND di2.diff_id (+) = im.diff_2
		   AND di3.diff_id (+) = im.diff_3
		   AND di4.diff_id (+) = im.diff_4
		   AND uil_11.item (+) = im.item
		   AND uil_11.uda_id (+) = 11
		) dv
;

COMMIT;

EOF

sqlplus -s ${UP} << EOF2

whenever sqlerror exit 1

set head off pages 0 lines 32676 feedb off tab off

SELECT 'INT_CNTL: CODE_TYPE=SYSO, CODE=$3, FROM (OLD) INTERVAL DATETIME=', cd.code_desc
  FROM code_detail cd
 WHERE cd.code_type = 'SYSO'
   AND cd.code = '$3'
;

COMMIT;

UPDATE code_detail cd
   SET code_desc = TO_CHAR(sysdate, 'YYYYMMDDHH24MISS')
 WHERE cd.code_type = 'SYSO'
   AND cd.code = '$3'
;

COMMIT;

SELECT 'INT_CNTL: CODE_TYPE=SYSO, CODE=$3,   TO (NEW) INTERVAL DATETIME=', cd.code_desc
  FROM code_detail cd
 WHERE cd.code_type = 'SYSO'
   AND cd.code = '$3'
;

EOF2

return $?