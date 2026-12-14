#----------------------------------------------------------
# Name: wd_162_rms_snapshot_wdw_v16.ksh
# Description: Copy ITEM_LOC_SOH table to be used for 162 report
#
# Parameters: none
# Output: standard logging.
# Notes:
# Revision History:
#----------------------------------------------------------

#!/bin/ksh

#usage
usage()
{
    printf "Usage: ${0}\n"
    exit 1
}

#main

if [[ $# -ne 0 ]]
then
    usage
    exit 1
fi

sqlplus -s $UP <<EOF
    WHENEVER SQLERROR EXIT 1
    SET HEAD OFF PAGES 0 LINES 32676 FEEDB OFF SERVEROUTPUT ON SIZE 200000


BEGIN

DELETE WD_RMS_INV_BAL@WD_WDPR_WMS16_WDW.WDW.DISNEY.COM;

commit;


INSERT INTO WD_RMS_INV_BAL@WD_WDPR_WMS16_WDW.WDW.DISNEY.COM
SELECT soh.ITEM, im.ITEM_DESC, soh.LOC, il.UNIT_RETAIL, ils.AV_COST, soh.SOH, soh.IN_TRANSIT_QTY
FROM (
    SELECT   ils.ITEM,
             200 LOC,
             SUM (ils.STOCK_ON_HAND) SOH,
             SUM (ils.in_transit_qty) AS IN_TRANSIT_QTY
    FROM WD_162_ITEM_LOC_SOH_COPY ils
    WHERE   ils.LOC_TYPE = 'W'
        AND ils.LOC IN (201)
    GROUP BY   ils.ITEM, 200) soh
INNER JOIN ITEM_MASTER im ON im.ITEM = soh.ITEM
INNER JOIN ITEM_LOC il ON im.ITEM = il.ITEM AND il.LOC IN (201)
INNER JOIN WD_162_ITEM_LOC_SOH_COPY ils ON il.ITEM = ils.ITEM AND ils.LOC IN (201);

COMMIT;

END;
/
EXIT;
EOF
exit $?
