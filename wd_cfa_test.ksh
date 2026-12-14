#----------------------------------------------------------
# Name:        ITEM LOC DEACTIVATION.
# Description: This script will deactivate ( on cloud) the parent item  combination , for which all the childs are de-activated
# Parameters:  Output File Path Name
# Revision History:
#
#!/bin/ksh
# wd_parent_item_loc_deactivate.ksh

#usage
CURSOR_SIZE_VAR=$1
SLEEP_VAR=$2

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
select ila.item,ila.item_parent,ila.loc,0,ila.taxable_ind,ila.loc_type,ila.status
from item_loc ila, item_master iem
where ila.status = 'A' and ila.loc_type='S' and
ila.item=400923665636 and ila.loc=10100523 and
      ila.item=iem.item --and iem.tran_level > iem.item_level
      and     not exists (select 1 from item_loc ilb
                where ila.item = ilb.item_parent and  ila.loc=ilb.loc
                 and ilb.status  in ('A','D','I'))
order by ila.loc,ila.item;
--FETCH FIRST $CURSOR_SIZE_VAR rows only;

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
   insert_status :=   wd_item_loc_deact_log_insert(rec.item,rec.loc,rec.loc_type,rec.taxable_ind, rec.status, 'C','P');
-- Give a sleep of 2/100 of second between two rib messages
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

