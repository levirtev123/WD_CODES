# Name:Workaround Item Loc Hist Data from WD_PARL_BDI_ITEM_LOC_HIST_IN
# Description: Copies Data Downloaded from  into ITEM_LOC_HIST Table
# Parameters:  Output File Path Name
# Revision History:
#

#!/bin/ksh

#usage

sqlplus -s $UP << EOF

whenever sqlerror exit 1

  MERGE INTO ITEM_LOC_HIST ilh
USING (
    SELECT *
    FROM WD_PARL_BDI_ITEM_LOC_HIST_IN
   WHERE eow_date = (SELECT MAX(eow_date) FROM WD_PARL_BDI_ITEM_LOC_HIST_IN)
) ilhicb
ON (
    ilh.item = ilhicb.item
    AND ilh.loc = ilhicb.location
    AND ilh.eow_date = ilhicb.eow_date
    AND ilh.sales_type = ilhicb.sales_type
)
WHEN MATCHED THEN
    UPDATE SET
        ilh.SALES_ISSUES = ilhicb.SALES_ISSUES,
        ilh.VALUE = ilhicb.VALUE,
        ilh.gp = ilhicb.gross_profit,
        ilh.stock = ilhicb.stock,
        ilh.retail = ilhicb.retail,
        ilh.av_cost = ilhicb.AV_COST,
        ilh.last_update_datetime = SYSDATE,
        ilh.last_update_id = 'wdpr_batch'
WHEN NOT MATCHED THEN
    INSERT (
        ITEM, LOC, LOC_TYPE, EOW_DATE, WEEK_454, MONTH_454, YEAR_454,
        SALES_TYPE, SALES_ISSUES, VALUE, GP, STOCK, RETAIL, AV_COST,
        CREATE_DATETIME, LAST_UPDATE_DATETIME, LAST_UPDATE_ID
    )
    VALUES (
        ilhicb.ITEM, ilhicb.LOCATION, ilhicb.LOC_TYPE, ilhicb.EOW_DATE, ilhicb.WEEK_454, ilhicb.MONTH_454, ilhicb.YEAR_454,
        ilhicb.SALES_TYPE, ilhicb.SALES_ISSUES, ilhicb.VALUE, ilhicb.GROSS_PROFIT, ilhicb.STOCK, ilhicb.RETAIL, ilhicb.AV_COST,
        ilhicb.CREATE_DATETIME, SYSDATE, 'wdpr_batch'
    );

/

EOF

exit $?
