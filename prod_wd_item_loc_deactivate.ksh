#----------------------------------------------------------
# Name:        ITEM LOC DEACTIVATION. 
# Description: This script will deactivate ( on cloud) the item /loc combination which are not in use.
# Parameters:  Output File Path Name
# Revision History:
# 
#!/bin/ksh
# wd_item_loc_deactivate.ksh

#usage
DAYS_AGO_VAR=$1
CURSOR_SIZE_VAR=$2
SLEEP_VAR=$3
#-LOC_LIST is maintained by MSA team
LOC_LIST_VAR=$4

sqlplus -s $UP << EOF

whenever sqlerror exit 1
DECLARE
 I_item_loc              WD_API_ITEM_LOC;
 L_item_loc_detail_tab   WD_API_ITEM_LOC_DETAIL_TAB;
 L_item_loc_detail       WD_API_ITEM_LOC_DETAIL;
 L_error_message         VARCHAR2(4000);
 a                       varchar2(4000);
 insert_status   NUMBER;
 sleep_time_in_deci NUMBER;


CURSOR cur_item_locs is
select il.item,il.item_parent,il.loc,ils.last_sold,il.taxable_ind,il.loc_type,il.status
from item_loc il, item_loc_soh ils 
where il.item=ils.item and il.loc=ils.loc 
and il.status = 'A'
and length(il.item) >= 12      -- Parent level items are <12 digits longs, so only find ranged non-parent level iems in item loc     
/*and il.loc not in (998, 201)   -- exclude locations such as warehouse */
and il.loc not in (SELECT LOCATION FROM loc_list_detail WHERE LOC_LIST = $LOC_LIST_VAR)
and trunc(il.create_datetime) < trunc(sysdate) - $DAYS_AGO_VAR  -- The item/loc record was created at least this many days_ago
/*  Special criteria to bypass the items that were all ranged to liquidation stores on 5/11/2019 */
/*
and (
        (trunc(il.create_datetime) <> to_date('2019-05-11','YYYY-MM-DD') and il.loc  in (13800706, 13804501, 13804502, 13804513))
        or 
        (il.loc not in (13800706, 13804501, 13804502, 13804513))
    )
*/

/* item loc SOH inclusion criteria */
and ils.stock_on_hand    = 0 
and ils.tsf_reserved_qty = 0 
and ils.tsf_expected_qty = 0 
and ils.in_transit_qty   = 0 
and (ils.last_sold is null or trunc(ils.last_sold) < trunc(sysdate) - $DAYS_AGO_VAR) 
and (ils.soh_update_datetime is null or trunc(ils.soh_update_datetime) < trunc(sysdate) - $DAYS_AGO_VAR)
and (ils.last_received is null or trunc(ils.last_received) < trunc(sysdate) - $DAYS_AGO_VAR)
/*Item master exclusion Criteria */
and not exists (  select 1 from item_master im
                where im.item = il.item 
                and 
                (im.status = 'W'  -- Item is in worksheet.  Skip it
                or im.dept in (165,195, 400)     -- exclude consignment , catchall and weather
                or im.inventory_ind = 'N'    -- exclude non invnetory (service skus)
                or im.item = '400175830417') -- exclude date for date item
)

/* Exclude items for item primary supplier 30197864 which is a book supplier.  SKUs are set up generically, by pricepoint instead of by book title */
AND NOT EXISTS  (select 1 from item_supplier isup  
                    where il.item = isup.item 
                    and isup.supplier = 30197864 
                    and isup.primary_supp_ind = 'Y'
                )
/* Repl item loc checks.   Item/locs  on RIL can not be included if it is not in A/Approved staus. Otherwise the RIL record is 
  likely in some sort of in-progress status such as W/Worksheet or S/Submitted.
  Also make sure the RIL record has not been added less than or equal to DAYS_AGO, this may mean that there are plans
  for it to be used in the location and it's just taken some time to get to having replenishment params set up.
  If item/loc has no RIL record to begin with, then it too can be included
*/
AND NOT EXISTS   ( select 1 from repl_item_loc ril   
                            where ril.item = il.item
                            and ril.location = il.loc
                            and 
                            (ril.status <> 'A'
                             or
                            trunc(ril.create_datetime) >= trunc(sysdate) - $DAYS_AGO_VAR  --record has existed for less than days_ago
                            )
                 )
/* No wd_fill_rate records exist for this item 
   Does this really matter?
   What happens to wd_fill_rate records where item_loc has gone to a 'C' status?
*/
AND NOT EXISTS ( select 1 from wd_fill_rate wfr    
                    where wfr.item = il.item
                    and   wfr.loc = il.loc
               )
/* Item/loc cannot be associated with a PO still in progress */
AND NOT EXISTS (select 1 from ordhead oh, ordloc ol
                where oh.order_no = ol.order_no 
                and oh.status in ('W', 'S', 'A')  --order is still potentially in progress
                and ol.location = il.loc
                and ol.item = il.item
                )
/* Item/loc cannot be associated with an allocation which has not yet been closed */
AND NOT EXISTS (select 1 from alloc_header ah, alloc_detail ad
                where ah.alloc_no = ad.alloc_no
                and ah.status in ('W','R','A') --allocation is still potentially in progress
                and ah.item = il.item
                and ad.to_loc = il.loc
                )
/* Item/loc cannot be associated with an active inbound transfer */
AND NOT EXISTS (select 1 from tsfhead th, tsfdetail td
                where th.tsf_no = td.tsf_no
                and th.status not in ('C','D') -- if it is not C/Complete or D/Delete then the transfer is in some way still active
                and th.to_loc = il.loc
                and td.item = il.loc
                )
order by il.loc
FETCH FIRST $CURSOR_SIZE_VAR rows only;

-- order by il.loc

BEGIN

select ($SLEEP_VAR/100) into sleep_time_in_deci from dual;

FOR rec IN cur_item_locs LOOP
   
   L_item_loc_detail := NULL;
   I_item_loc := NULL;   

   L_item_loc_detail_tab := WD_API_ITEM_LOC_DETAIL_TAB();
   L_item_loc_detail := wd_api_item_loc_detail(rec.loc, 'C', rec.taxable_ind, NULL);
   L_item_loc_detail_tab.EXTEND();
   L_item_loc_detail_tab(L_item_loc_detail_tab.COUNT) := L_item_loc_detail;
   I_item_loc := wd_api_item_loc(rec.item, rec.loc_type, L_item_loc_detail_tab);
   a:= wd_api_itemLoc_sql.itemLocMod(L_error_message, I_item_loc);  
   insert_status :=   wd_item_loc_deact_log_insert(rec.item,rec.loc,rec.loc_type,rec.taxable_ind, rec.status, 'C');
-- Give a sleep of 2/100 of second between two rib messages
--   DBMS_LOCK.sleep (sleep_time_in_deci);
  DBMS_LOCK.sleep ($SLEEP_VAR);
END LOOP;
commit;
EXCEPTION
    WHEN OTHERS THEN
        l_error_message := TO_CHAR(sqlcode)
                           || ' - '
                           || sqlerrm;
        ROLLBACK;
END;
/

EOF

exit $?
