#----------------------------------------------------------
# Name:        FI076 Exchange Rate Upload
# Description: Injects RIB messages from WDPR WD_FI076_SAP_EXC_RATES_EXT_TAB into cloud RIB to update CURRENCY_RATES table
# Parameters:  Output File Path Name
# Output:      Comma delimited extract of item_loc records
# Revision History:
# 

#!/bin/ksh
# wd_exchange_rate_upload.ksh

#usage

sqlplus -s $UP << EOF
set serveroutput on size unlimited

var prog_status number
exec :prog_status := 0;

whenever sqlerror exit 1

DECLARE

 L_error_message         VARCHAR2(255);
 L_message               VARCHAR2(32767);
 PROGRAM_ERROR    EXCEPTION;
 ERROR_IN_API      EXCEPTION;

CURSOR C_NEW_RATES IS
SELECT TRIM(sap.TO_CURRENCY) AS FROM_CURRENCY
     , TRIM(sap.FROM_CURRENCY) AS TO_CURRENCY, 
       TO_CHAR(SYSDATE + 1,'YYYY-MM-DD') || 'T00:00:00-00:00' AS VALID_FROM, --TO_CHAR(TO_DATE(TRIM(sap.VALID_FROM), 'YYYYMMDD'), 'YYYY-MM-DD') || 'T00:00:00-00:00' AS VALID_FROM, 
       CASE WHEN sap.EXCHANGE_RATE < 0 THEN  ABS(TRIM(sap.EXCHANGE_RATE)) ELSE
             1/TRIM(sap.EXCHANGE_RATE) END AS EXCHANGE_RATE 
       , 'C'AS RATE_TYPE 
FROM WD_FI076_SAP_EXC_RATES_EXT_TAB sap
    INNER JOIN currencies c ON TRIM(UPPER(sap.FROM_CURRENCY)) = TRIM(UPPER(c.currency_code))
    LEFT OUTER JOIN currency_rates rms ON sap.FROM_CURRENCY = rms.CURRENCY_CODE
WHERE rms.CURRENCY_CODE IS NULL
    OR TO_DATE(sap.VALID_FROM, 'YYYYMMDD') <> TO_DATE(TO_CHAR(rms.EFFECTIVE_DATE, 'MM/DD/YYYY'),'YYYYMMDD')
    OR (CASE WHEN sap.EXCHANGE_RATE < 0 THEN  ABS(TRIM(sap.EXCHANGE_RATE)) ELSE 1/TRIM(sap.EXCHANGE_RATE) END) <> rms.EXCHANGE_RATE
UNION ALL
SELECT TRIM(sap.TO_CURRENCY) AS FROM_CURRENCY, 
       TRIM(sap.FROM_CURRENCY) AS TO_CURRENCY, 
        TO_CHAR(SYSDATE + 1,'YYYY-MM-DD') || 'T00:00:00-00:00' AS VALID_FROM, --TO_CHAR(TO_DATE(TRIM(sap.VALID_FROM), 'YYYYMMDD'), 'YYYY-MM-DD') || 'T00:00:00-00:00' AS VALID_FROM, 
        CASE WHEN sap.EXCHANGE_RATE < 0 THEN  ABS(TRIM(sap.EXCHANGE_RATE)) ELSE
             1/TRIM(sap.EXCHANGE_RATE) END AS EXCHANGE_RATE      
        , 'O'AS RATE_TYPE 
FROM WD_FI076_SAP_EXC_RATES_EXT_TAB sap
    INNER JOIN currencies c ON TRIM(UPPER(sap.FROM_CURRENCY)) = TRIM(UPPER(c.currency_code))
    LEFT OUTER JOIN currency_rates rms ON sap.FROM_CURRENCY = rms.CURRENCY_CODE
WHERE rms.CURRENCY_CODE IS NULL
    OR TO_DATE(sap.VALID_FROM, 'YYYYMMDD') <> TO_DATE(TO_CHAR(rms.EFFECTIVE_DATE, 'MM/DD/YYYY'),'YYYYMMDD')
    OR (CASE WHEN sap.EXCHANGE_RATE < 0 THEN  ABS(TRIM(sap.EXCHANGE_RATE)) ELSE 1/TRIM(sap.EXCHANGE_RATE) END) <> rms.EXCHANGE_RATE;


BEGIN

for recnd in C_NEW_RATES LOOP

dbms_output.put_line(recnd.FROM_CURRENCY || ' ' ||  recnd.TO_CURRENCY || ' ' ||  recnd.VALID_FROM || ' ' ||  recnd.EXCHANGE_RATE || ' ' ||  recnd.RATE_TYPE);

   L_message := wd_api_currate_sql.CurrateCre(L_error_message, recnd.FROM_CURRENCY, recnd.TO_CURRENCY, recnd.VALID_FROM, recnd.EXCHANGE_RATE, recnd.RATE_TYPE);
    if L_error_message IS NOT NULL then
      RAISE ERROR_IN_API;
    end if;
    
    dbms_output.put_line('L_message ' || L_message);
    
end LOOP;
    --        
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