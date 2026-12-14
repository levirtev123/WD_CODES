#----------------------------------------------------------
# Name:        Item Loc Hist Data Upload
# Description: Copies Data Downloaded from BDI into ITEM_LOC_HIST Table
# Parameters:  Output File Path Name
# Revision History:
# 

#!/bin/ksh
# wd_item_loc_hist_load_merge.ksh

#usage

sqlplus -s $UP << EOF

whenever sqlerror exit 1

   MERGE /*+ PARALLEL(8) */ INTO item_loc_hist ilh
   USING ( SELECT * from item_loc_hist_in@WD_RMSDAS_BDI.WDW.DISNEY.COM) ilhi
    ON (ilh.item = ilhi.item AND ilh.loc = ilhi.location AND ilh.eow_date = ilhi.eow_date and ilh.sales_type = ilhi.sales_type)
   WHEN MATCHED THEN
      UPDATE SET ilh.SALES_ISSUES = ilhi.SALES_ISSUES,
			     ilh.VALUE = ilhi.VALUE,
			     ilh.gp = ilhi.gross_profit,
		         ilh.stock = ilhi.stock,
			     ilh.retail = ilhi.retail,
			     ilh.av_cost = ilhi.AV_COST,
			     ilh.last_update_datetime = sysdate,
			     ilh.last_update_id = 'wdpr_batch';
				 
    COMMIT;

    DELETE 
    FROM item_loc_hist_in@WD_RMSDAS_BDI.WDW.DISNEY.COM;
    
    COMMIT;
/

EOF

exit $?

