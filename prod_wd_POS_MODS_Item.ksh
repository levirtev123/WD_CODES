#!/bin/ksh
#----------------------------------------------------------
# Name: wd_POS_MODS_Item.ksh
# Description: Update POS_MODS for Item Maintenance Tracking
# Usage: wd_POS_MODS_Item.ksh UDA_List
#
#  Example:
#   UDA_List=(113,4702)
#
# Revision History:
#   2018-06-30 - Brian Stewart - prepared for V16
#
#----------------------------------------------------------

if [ $# -ne 1 ]; then
  echo "ERROR: Incorrect number of Parameters"
  echo "USAGE: $0 UDA_List"
  exit 1
else
  UDA_List=$1
fi

echo "UDA_List=${UDA_List}"

err=0

sqlplus -s $UP << EOF1

whenever sqlerror exit 1

set echo off feedback off verify off termout off lines 1000 pages 0 serveroutput on

DECLARE

BEGIN

MERGE INTO pos_mods dest
USING (
SELECT TO_NUMBER(posv.tran_type) tran_type
      ,posv.item item
      ,posv.ref_item ref_item
      ,posv.store store
      ,posv.last_update_datetime last_update_datetime
      ,posv.update_source update_source
  FROM (
-- ITEM_MASTER
SELECT TO_CHAR(CASE WHEN imav.change_type = 'I' 
                    OR ((select count(*) from wdpr.item_master_au im where im.item = imav.item and new_status = 'A') = 1 AND imav.change_type = 'U' AND (imav.new_status != imav.old_status))  THEN 1
            WHEN imav.change_type = 'D' THEN 21
            ELSE 25 end) tran_type
         ,imav.item item
         ,NULL ref_item
         ,il.loc store
         ,imav.modify_date last_update_datetime
         ,'ima' update_source
     FROM item_loc il
         ,(SELECT DISTINCT ima.item
                 ,ima.change_type
                 ,ima.modify_date
                 ,NVL(ima.new_status, ' ') AS new_status
                 ,NVL(ima.old_status, ' ') AS old_status
             FROM item_master_au ima
            WHERE ima.new_item_level = ima.new_tran_level
              AND ima.new_status not in ('W', 'S')
              AND ((NVL(ima.new_status, ' ') != NVL(ima.old_status, ' '))
               OR  (NVL(ima.new_item_desc, ' ') != NVL(ima.old_item_desc, ' '))
               OR  (NVL(ima.new_short_desc, ' ') != NVL(ima.old_short_desc, ' '))
               OR  (NVL(ima.new_dept, 0) != NVL(ima.old_dept, 0))
               OR  (NVL(ima.new_class, 0) != NVL(ima.old_class, 0))
               OR  (NVL(ima.new_subclass, 0) != NVL(ima.old_subclass, 0))
               OR  (NVL(ima.new_sellable_ind, ' ') != NVL(ima.old_sellable_ind, ' '))
               OR  (NVL(ima.new_catch_weight_ind, ' ') != NVL(ima.old_catch_weight_ind, ' '))
               OR  (NVL(ima.change_type, ' ') != 'U'))
                AND ima.modify_date > (SELECT cd.last_update_datetime
                                       FROM wd_code_detail cd
                                      WHERE cd.code_type = 'SYSO'
                                        AND cd.code = 'PITM')
                                        ) imav
    WHERE il.item = imav.item
      AND il.loc_type = 'S' 
UNION ALL
-- ITEM_LOC
   SELECT DECODE(ilav.change_type, 'I', '1', 'D', '21', '25') tran_type
         ,ilav.item item
         ,NULL ref_item
         ,ilav.loc store
         ,ilav.modify_date last_update_datetime
         ,'ila' update_source
     FROM item_master im
         ,(SELECT DISTINCT ila.item
                 ,ila.loc
                 ,ila.change_type
                 ,ila.modify_date
             FROM item_loc_au ila
            WHERE ila.new_loc_type = 'S'
              AND ((NVL(ila.new_status, ' ') != NVL(ila.old_status, ' '))
               OR  (NVL(ila.new_taxable_ind, ' ') != NVL(ila.old_taxable_ind, ' '))
               OR  (NVL(ila.new_unit_retail, 0) != NVL(ila.old_unit_retail, 0))
               OR  (NVL(ila.new_selling_unit_retail, 0) != NVL(ila.old_selling_unit_retail, 0))
               OR  (NVL(ila.new_selling_uom, ' ') != NVL(ila.old_selling_uom, ' '))
               OR  (NVL(ila.change_type, ' ') != 'U'))
			   AND not exists (select 1 from WD_ITEM_LOC_DEACTIVATE_LOG wi 
	                  where  trunc(wi.DEACTIVATION_DATE) = trunc(sysdate) 
		              and ila.item=wi.item and ila.loc=wi.loc )
              --AND ila.modify_date > (SELECT TO_DATE(cd.code_desc, 'YYYYMMDDHH24MISS')
                AND ila.modify_date > (SELECT cd.last_update_datetime
                                       FROM wd_code_detail cd
                                      WHERE cd.code_type = 'SYSO'
                                        AND cd.code = 'PITM')) ilav
    WHERE im.item = ilav.item
      AND im.item_level = im.tran_level
      AND im.status not in ('W', 'S') 
UNION ALL
-- ITEM_LOC REF
   SELECT DECODE(ilav.change_type, 'I', '2', 'D', '22', '25') tran_type
         ,ilav.item item
         ,im_ref.item ref_item
         ,ilav.loc store
         ,ilav.modify_date last_update_datetime
         ,'ila_ref' update_source
     FROM item_master im
         ,item_master im_ref
         ,(SELECT DISTINCT ila.item
                 ,null as ref_item
                 ,ila.loc
                 ,ila.change_type
                 ,MAX(ila.modify_date) modify_date
             FROM item_loc_au ila
            WHERE ila.new_loc_type = 'S'
              AND ((NVL(ila.new_status, ' ') != NVL(ila.old_status, ' '))
               OR  (NVL(ila.change_type, ' ') != 'U'))
                AND ila.modify_date > (SELECT cd.last_update_datetime
                                       FROM wd_code_detail cd
                                      WHERE cd.code_type = 'SYSO'
                                        AND cd.code = 'PITM')
		       AND not exists (select 1 from WD_ITEM_LOC_DEACTIVATE_LOG wi 
		                       where  trunc(wi.DEACTIVATION_DATE) = trunc(sysdate) 
						       and ila.item=wi.item and ila.loc=wi.loc )
         GROUP BY ila.item, ila.loc, ila.change_type
         UNION ALL
        SELECT DISTINCT 
                  ima.new_item_parent
                 ,ima.item ref_item
                 ,il.loc as loc
                 ,case when ima.new_create_datetime > (SELECT cd.last_update_datetime
                                       FROM wd_code_detail cd
                                      WHERE cd.code_type = 'SYSO'
                                        AND cd.code = 'PITM') then 'I' else ima.change_type end as change_type
                 ,ima.modify_date
             FROM item_master_au ima, item_loc il
            WHERE ima.new_item_level > ima.new_tran_level
              AND ima.new_item_parent = il.item
              AND il.loc_type = 'S'
              AND ima.new_status not in ('W', 'S')              
              AND ((NVL(ima.new_status, ' ') != NVL(ima.old_status, ' '))
               OR  (NVL(ima.new_item_desc, ' ') != NVL(ima.old_item_desc, ' '))
               OR  (NVL(ima.new_short_desc, ' ') != NVL(ima.old_short_desc, ' '))
               OR  (NVL(ima.new_dept, 0) != NVL(ima.old_dept, 0))
               OR  (NVL(ima.new_class, 0) != NVL(ima.old_class, 0))
               OR  (NVL(ima.new_subclass, 0) != NVL(ima.old_subclass, 0))
               OR  (NVL(ima.new_sellable_ind, ' ') != NVL(ima.old_sellable_ind, ' '))
               OR  (NVL(ima.new_catch_weight_ind, ' ') != NVL(ima.old_catch_weight_ind, ' '))
               OR  (NVL(ima.change_type, ' ') != 'U'))
                AND ima.modify_date > (SELECT cd.last_update_datetime
                                      FROM wd_code_detail cd
                                      WHERE cd.code_type = 'SYSO'
                                        AND cd.code = 'PITM')) ilav
    WHERE im.item = ilav.item
      AND im.item_level = im.tran_level
      AND im.status not in ('W', 'S')
      AND im_ref.item_parent = ilav.item
      AND (im_ref.item = ilav.ref_item or ilav.ref_item is null)
UNION ALL
-- ITEM_LOC_TRAITS
   SELECT '52' tran_type
         ,iltav.item item
         ,NULL ref_item
         ,il.loc store
         ,iltav.modify_date last_update_datetime
         ,'ilta_52' update_source
     FROM item_master im
         ,item_loc il
         ,(SELECT DISTINCT ilta.item
                 ,ilta.loc
                 ,ilta.modify_date
             FROM item_loc_traits_au ilta
            WHERE ((NVL(ilta.new_manual_price_entry, ' ') != NVL(ilta.old_manual_price_entry, ' '))
               OR  (NVL(ilta.new_elect_mtk_clubs, ' ') != NVL(ilta.old_elect_mtk_clubs, ' '))
               OR  (NVL(ilta.change_type, ' ') = 'I'))
              --AND ilta.modify_date > (SELECT TO_DATE(cd.code_desc, 'YYYYMMDDHH24MISS')
			    AND not exists (select 1 from WD_ITEM_LOC_DEACTIVATE_LOG wi 
		                where  trunc(wi.DEACTIVATION_DATE) = trunc(sysdate) 
						and ilta.item=wi.item and ilta.loc=wi.loc )
                AND ilta.modify_date > (SELECT cd.last_update_datetime
                                        FROM wd_code_detail cd
                                       WHERE cd.code_type = 'SYSO'
                                         AND cd.code = 'PITM')) iltav
    WHERE im.item = iltav.item
      AND im.item_level = im.tran_level
      AND im.status = 'A'
      AND il.item = iltav.item
      AND il.loc = iltav.loc
      AND il.loc_type = 'S'
UNION ALL
-- WD_ITEM_ATTRIBUTES RTP/CAP
   SELECT '56' tran_type
         ,wiaav.item item
         ,NULL ref_item
         ,il.loc store
         ,wiaav.modify_date last_update_datetime
         ,'wiaa_56' update_source
     FROM item_master im
         ,item_loc il
         ,(SELECT DISTINCT wiaa.item
                 ,wiaa.modify_date
             FROM wd_item_attributes_au wiaa
            WHERE ((NVL(wiaa.new_issue_no, ' ') != NVL(wiaa.old_issue_no, ' '))
               OR  (NVL(wiaa.new_royalty_ind, ' ') != NVL(wiaa.old_royalty_ind, ' '))
               OR  (NVL(wiaa.new_material_no, ' ') != NVL(wiaa.old_material_no, ' '))
               OR  (NVL(wiaa.new_dist_channel, ' ') != NVL(wiaa.old_dist_channel, ' '))
               OR  (NVL(wiaa.new_rtp_revenue_acct, ' ') != NVL(wiaa.old_rtp_revenue_acct, ' '))
               OR  (NVL(wiaa.change_type, ' ') = 'I'))
              --AND wiaa.modify_date > (SELECT TO_DATE(cd.code_desc, 'YYYYMMDDHH24MISS')
                AND wiaa.modify_date > (SELECT cd.last_update_datetime
                                        FROM wd_code_detail cd
                                       WHERE cd.code_type = 'SYSO'
                                         AND cd.code = 'PITM')) wiaav
    WHERE im.item = wiaav.item
      AND im.item_level = im.tran_level
      AND im.status = 'A'
      AND il.item = wiaav.item
      AND il.loc_type = 'S'
UNION ALL
-- WD_ITEM_ATTRIBUTES POS
   SELECT '57' tran_type
         ,wiaav.item item
         ,NULL ref_item
         ,il.loc store
         ,wiaav.modify_date last_update_datetime
         ,'wiaa_57' update_source
     FROM item_master im
         ,item_loc il
         ,(SELECT DISTINCT wiaa.item
                 ,wiaa.modify_date
             FROM wd_item_attributes_au wiaa
            WHERE ((NVL(wiaa.new_pos_disc_elig_type, ' ') != NVL(wiaa.old_pos_disc_elig_type, ' '))
               OR  (NVL(wiaa.new_voucher_print_ind, ' ') != NVL(wiaa.old_voucher_print_ind, ' '))
               OR  (NVL(wiaa.new_rtp_item_type, ' ') != NVL(wiaa.old_rtp_item_type, ' '))
               OR  (NVL(wiaa.change_type, ' ') = 'I'))
              --AND wiaa.modify_date > (SELECT TO_DATE(cd.code_desc, 'YYYYMMDDHH24MISS')
                AND wiaa.modify_date > (SELECT cd.last_update_datetime
                                        FROM wd_code_detail cd
                                       WHERE cd.code_type = 'SYSO'
                                         AND cd.code = 'PITM')) wiaav
    WHERE im.item = wiaav.item
      AND im.item_level = im.tran_level
      AND im.status = 'A'
      AND il.item = wiaav.item
      AND il.loc_type = 'S'
UNION ALL
-- WD_ITEM_ALT_MERCH_HIER RTP
   SELECT '56' tran_type
         ,wiamhv.item item
         ,NULL ref_item
         ,il.loc store
         ,wiamhv.last_update_date last_update_datetime
         ,'wiamh' update_source
     FROM item_master im
         ,item_loc il
         ,store_hierarchy sh
         ,(SELECT wiamh.item
                ,wiamh.last_update_date
                ,wiamh.chain
             FROM wd_item_alt_merch_hier wiamh
              WHERE wiamh.last_update_date > (SELECT cd.last_update_datetime
                                              FROM wd_code_detail cd
                                             WHERE cd.code_type = 'SYSO'
                                               AND cd.code = 'PITM')
                                               ) wiamhv
    WHERE im.item = wiamhv.item
      AND im.item_level = im.tran_level
      AND im.status = 'A'
      AND il.item = wiamhv.item
      AND il.loc_type = 'S'
      AND il.loc = sh.store
      AND sh.chain = wiamhv.chain
UNION ALL
-- ITEM_UDA
   SELECT '57' tran_type
         ,uilv.item item
         ,NULL ref_item
         ,il.loc store
         ,uilv.last_update_datetime last_update_datetime
         ,'uil' update_source
     FROM item_master im
         ,item_loc il
         ,(SELECT uil.item
                 ,uil.last_update_datetime
             FROM uda_item_lov uil
            WHERE uil.uda_id IN ${UDA_List}
              AND uil.last_update_datetime > (SELECT TO_DATE(cd.code_desc, 'YYYYMMDDHH24MISS')
                                                FROM wd_code_detail cd
                                               WHERE cd.code_type = 'SYSO'
                                                 AND cd.code = 'PITM')) uilv
    WHERE im.item = uilv.item
      AND im.item_level = im.tran_level
      AND im.status = 'A'
      AND il.item = uilv.item
      AND il.loc_type = 'S'
      ) posv
) src
   ON (dest.tran_type = src.tran_type
   AND dest.item      = src.item
   AND dest.ref_item  = src.ref_item
   AND dest.store     = src.store)
WHEN MATCHED THEN 
   UPDATE SET dest.last_update_datetime = src.last_update_datetime
             ,dest.last_update_id       = src.update_source
             ,dest.pos_mods_datetime = sysdate
WHEN NOT MATCHED THEN
   INSERT (dest.tran_type
          ,dest.item
          ,dest.ref_item
          ,dest.store
          ,dest.last_update_datetime
          ,dest.last_update_id)
   VALUES (src.tran_type
          ,src.item
          ,src.ref_item
          ,src.store
          ,src.last_update_datetime
          ,src.update_source)
;

dbms_output.put_line('POS_MODS Rows Merged=' || sql%rowcount);
dbms_output.put_line(CHR(10));

COMMIT;

END;
/

EOF1

err=$?
if [ ${err} -ne 0 ]; then
    echo =====================================================================
    echo "ERROR: MERGE pos_mods SQL FAILED - error code = $err"
    echo =====================================================================
    exit 1
fi

sqlplus -s $UP << EOF2

whenever sqlerror exit 1

set head off pages 0 lines 32676 feedb off tab off

SELECT 'INT_CNTL: CODE_TYPE=SYSO, CODE=PITM, FROM (OLD) INTERVAL DATETIME=' || cd.code_desc
  FROM wd_code_detail cd
WHERE cd.code_type = 'SYSO'
   AND cd.code = 'PITM'
;

UPDATE wd_code_detail cd
   --SET code_desc = TO_CHAR(sysdate, 'YYYYMMDDHH24MISS')
     SET code_desc = (SELECT TO_CHAR(current_local_ts,'YYYYMMDDHH24MISS') FROM ggadm.gg_lag)
      ,last_update_datetime = sysdate
      ,last_update_id = 'wd_POS_MODS_Item'
WHERE cd.code_type = 'SYSO'
  AND cd.code = 'PITM'
;

COMMIT;

EOF2

err=$?
if [ ${err} -ne 0 ]; then
  echo =====================================================================
  echo "ERROR: UPDATE wd_code_detail SQL FAILED for code_type SYSO and code PITM - error code = $err"
  echo =====================================================================
  exit 1
fi

sqlplus -s $UP << EOF3

whenever sqlerror exit 1

set head off pages 0 lines 32676 feedb off tab off

SELECT 'INT_CNTL: CODE_TYPE=SYSO, CODE=PITM,   TO (NEW) INTERVAL DATETIME=' || cd.code_desc
  FROM wd_code_detail cd
WHERE cd.code_type = 'SYSO'
   AND cd.code = 'PITM'
;

EOF3

exit $?