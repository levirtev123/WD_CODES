 #!/bin/ksh

sqlplus -s $UP << EOF 

whenever sqlerror exit 1

DECLARE 

O_error_message         VARCHAR2(255);
L_program       VARCHAR2(64)   := 'WD_BDI_WORKAROUND';
v_merge_count 	NUMBER;

CURSOR GET_DEPS IS
	SELECT DEPT 
	FROM DEPS
	WHERE DEPT > 500 ;

BEGIN

	FOR REC IN GET_DEPS LOOP
	MERGE /*+ PARALLEL(8) */ INTO WD_PARL_BDI_ITEM_LOC_HIST_IN ILH
	USING 
((SELECT 
		TD.ITEM AS ITEM
		,LOCATION AS LOC
		,TD.LOC_TYPE
		,WEEK_END AS EOW_DATE
		,CURR_454_WEEK AS WEEK_454
		,CURR_454_MONTH AS MONTH_454
		,WEEK_YEAR AS YEAR_454
		,NVL(SALES_TYPE,'I') AS SALES_TYPE
		,SUM(UNITS) AS SALES_ISSUES
		,SUM(TOTAL_RETAIL) AS VALUE
		,SUM(TOTAL_RETAIL) - SUM(TOTAL_COST) AS GP
		,MAX(SOH.STOCK_ON_HAND) AS STOCK
		,MAX(IL.UNIT_RETAIL) AS RETAIL
		,MAX(TD.AV_COST) AS AV_COST
		,SYSDATE AS CREATE_DATETIME
		,SYSDATE AS LAST_UPDATE_DATETIME
		,'RMS_SYS' AS LAST_UPDATE_ID
	FROM TRAN_DATA_HISTORY TD
		JOIN ITEM_MASTER IM ON TD.ITEM = IM.ITEM
		JOIN ITEM_LOC_SOH SOH ON TD.ITEM = SOH.ITEM AND TD.LOCATION = SOH.LOC
		JOIN ITEM_LOC IL ON IL.ITEM = SOH.ITEM AND IL.LOC = SOH.LOC
		JOIN (SELECT RDF_WEEK, MIN(TO_DATE(RC.RDF_DAY, 'YYYYMMDD')) AS WEEK_START, MAX(TO_DATE(RC.RDF_DAY, 'YYYYMMDD')) AS WEEK_END, SUBSTR(RDF_YEAR,2,4) AS WEEK_YEAR
			FROM WD_RDF_CALENDAR RC
			WHERE TO_DATE(RC.RDF_DAY,'YYYYMMDD') <= (SELECT VDATE-1 FROM PERIOD)
			AND to_date(rc.rdf_day,'YYYYMMDD') >= (select VDATE - 1-6 FROM PERIOD)
			GROUP BY RDF_WEEK, SUBSTR(RDF_YEAR,2,4)) CAL ON TD.TRAN_DATE >= CAL.WEEK_START AND TD.TRAN_DATE <= CAL.WEEK_END
		CROSS JOIN PERIOD P
	WHERE ((TD.LOC_TYPE='S' AND TRAN_CODE IN (1,3,4))
    OR (TD.LOC_TYPE='W' AND TRAN_CODE IN (32)))
   AND (IM.DEPT>500 OR IM.DEPT IN (195,400,401))
	--	AND (IM.DEPT = REC.DEPT OR IM.DEPT IN (195,400,401))
	GROUP BY 
		TD.ITEM
		,LOCATION 
		,TD.LOC_TYPE
		,WEEK_END 
		,CURR_454_WEEK
		,CURR_454_MONTH
		,WEEK_YEAR
		,SALES_TYPE
		HAVING SUM(UNITS) <> 0)) S
		ON (ILH.ITEM = S.ITEM AND ILH.LOCATION = S.LOC AND ILH.EOW_DATE = S.EOW_DATE)
	WHEN NOT MATCHED THEN INSERT (ITEM, LOCATION, LOC_TYPE, EOW_DATE, WEEK_454, MONTH_454, 
                                  YEAR_454, SALES_TYPE, SALES_ISSUES, VALUE, GROSS_PROFIT, 
                                  STOCK, RETAIL, AV_COST, CREATE_DATETIME, LAST_UPDATE_DATETIME, 
                                  LAST_UPDATE_ID)
                          VALUES (S.ITEM, S.LOC, S.LOC_TYPE, S.EOW_DATE, S.WEEK_454, S.MONTH_454, 
                                  S.YEAR_454, S.SALES_TYPE, S.SALES_ISSUES, S.VALUE, S.GP, 
                                  S.STOCK, S.RETAIL, S.AV_COST, S.CREATE_DATETIME, S.LAST_UPDATE_DATETIME, 
                                  S.LAST_UPDATE_ID);
	COMMIT;	
		 v_merge_count := SQL%ROWCOUNT;
	END LOOP;
	
	EXCEPTION
        when OTHERS then
             O_error_message := SQL_LIB.CREATE_MSG('PACKAGE_ERROR',
                                                   SQLERRM,
                                                   L_program,
                                                   to_char(SQLCODE));

             ROLLBACK;
             RAISE;
END;

/



EOF

err=$?

if [ $err -ne 0 ]; then
    echo ===================================================================== Error
    echo "ERROR: MERGE WD_PARL_BDI_ITEM_LOC_HIST_IN FAILED - error code = $err" 
    echo ===================================================================== 
    return $err
fi

exit $?

