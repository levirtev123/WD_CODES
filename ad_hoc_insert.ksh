#----------------------------------------------------------
# Name:        Item Loc Hist Data Upload
# Description: Copies Data Downloaded from BDI into ITEM_LOC_HIST Table
# Parameters:  Output File Path Name
# Revision History:
# 

#!/bin/ksh
# wd_item_loc_hist_load.ksh

#usage
echo $UP
sqlplus -s $UP << EOF

whenever sqlerror exit 1

DECLARE
l_cnt number(10);

BEGIN

   MERGE INTO WD_ITEM_ALT_MERCH_HIER a
   USING ( SELECT * from WD_ITEM_ALT_MERCH_HIER_07312024) b
    ON (a.item = b.item AND a.chain = b.chain)
   WHEN MATCHED THEN
      UPDATE SET a.dept = b.dept,
 			     a.class = b.class,
 			     a.subclass = b.subclass,
 		         a.last_update_id = b.last_update_id,
 			     a.last_update_date = sysdate
   WHEN NOT MATCHED THEN
     INSERT (item,chain,dept,class,subclass,last_update_id,last_update_date) 
	 VALUES (b.item,b.chain,b.dept,b.class,b.subclass,b.last_update_id,sysdate);



COMMIT;
EXCEPTION
   WHEN OTHERS THEN
   dbms_output.put_line(SQLERRM);
END;
/

EOF

exit $?

