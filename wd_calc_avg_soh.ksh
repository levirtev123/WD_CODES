#!/bin/ksh #----------------------------------------------------------
# Name: wd_calc_avg_soh.ksh # Description: Populates the WD_ITEM_LOC_AVG_SOH table with the average # daily stock on hand per item location #Used for the interface to RISE meant for Find Merchandise stock levels #----------------------------------------------------------
sqlplus -s $UP << EOF1
whenever sqlerror
exit 1 set head off pages 0 lines 32676 feedb off tab off
BEGIN
        EXECUTE IMMEDIATE ('TRUNCATE TABLE WD_ITEM_LOC_AVG_SOH');
        INSERT INTO WD_ITEM_LOC_AVG_SOH
        SELECT
               ITEM,
               LOCATION,
               AVG(UNITS) AS AVERAGE_ON_HAND
        FROM
                WD_FIF_SAP_STG CROSS
        JOIN
                PERIOD
        WHERE
                TRAN_CODE = 59 AND TRAN_DATE > (VDATE - 15)
        GROUP BY
                ITEM,
                LOCATION
        HAVING
                AVG(UNITS) > 0;
        COMMIT;
END;
/ EOF1 err=$?
if
        [ $err -ne 0 ];
then
        echo ===================================================================== echo "ERROR: Calculate Average Stock on Hand Failed - error code = $err" echo =====================================================================
        exit 1 
		fi
