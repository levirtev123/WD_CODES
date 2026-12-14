create or replace package body WD_REPL_MATRIX_SQL as
-------------------------------------------------------------------------------------------------
-- Module Name: WD_REPL_MATRIX_SQL.pls
-- Description: This package is used to populate repl matrix table
--
-- Modification History
-- Version Date      Developer   Issue    Description
-- ======= ========= =========== ======== =======================================================
-- 1.00    07-Nov-25 S Suresh             Initial Version.
-------------------------------------------------------------------------------------------------
lp_package_name varchar2(100) := 'WD_REPL_MATRIX_SQL';
-------------------------------------------------------------------------------------------------
   -- Function Name: LOAD_REPL_MATRIX_TO_STG
   -- Purpose:       Load the repl data from external table to staging 
   -------------------------------------------------------------------------------------------------
   FUNCTION LOAD_REPL_MATRIX_TO_STG (O_error_message  IN OUT VARCHAR2
                                    ,L_user           IN     VARCHAR2)
   RETURN  BOOLEAN is
   L_program VARCHAR2(100) := 'LOAD_REPL_MATRIX_TO_STG';
   BEGIN
   --wdpr.wdpr_truncate_table('WD_REPL_MATRIX_STG');
   insert into WD_REPL_MATRIX_STG (       
       LOCATION,
	   ITEM,
       LOC_TYPE,
       ITEM_PARENT,
       DEPT,
       CLASS,
       SUBCLASS,
       REVIEW_CYCLE,
       ACTIVATE_DATE,
       DEACTIVATE_DATE,
       PRES_STOCK,
       LAST_REVIEW_DATE,
       NEXT_REVIEW_DATE,
       CREATE_DATETIME,
       LAST_UPDATE_DATETIME,
       LAST_UPDATE_ID,
       ERR_MSG,
       PROCESSED_IND) SELECT STORE,
	   ITEM,    
       NULL,
       NULL,
       0,
       0,
       0,
       NULL,
       ACTIVATE_DATE, --to_date(ACTIVATE_DATE, 'DD/MM/YYYY'),
       NULL,
       PQ,      --PRES_STOCK,
       NULL,
       NULL,
       SYSDATE,
	   NULL,
       L_user,
       NULL,
       'N'
from WDPR.WD_REPL_MATRIX_EXT_TAB ;
   return true;
   EXCEPTION
      when OTHERS then
	    O_error_message := SQL_LIB.CREATE_MSG('PACKAGE_ERROR',
                                            SQLERRM,
                                            L_program,
                                            to_char(SQLCODE));
		return false;
   END LOAD_REPL_MATRIX_TO_STG;
-------------------------------------------------------------------------------------------------
   -- Function Name: VALIDATE_REPL_RECORDS
   -- Purpose:       Validate the Uploaded data in staging table
   -------------------------------------------------------------------------------------------------
  FUNCTION VALIDATE_REPL_RECORDS (O_error_message  IN OUT VARCHAR2)
  RETURN BOOLEAN is
   L_program VARCHAR2(100) := 'VALIDATE_REPL_RECORDS';   
   L_ERR_IND VARCHAR2(1) :='E';
   BEGIN
    UPDATE WD_REPL_MATRIX_STG sg SET ERR_MSG='NULLS ARE NOT ALLOWED',PROCESSED_IND='E'
	WHERE PROCESSED_IND='N' AND (sg.ITEM IS NULL OR sg.LOCATION IS NULL OR sg.PRES_STOCK IS NULL
	OR ACTIVATE_DATE IS NULL);
    UPDATE WD_REPL_MATRIX_STG sg SET ERR_MSG='ITEM NOT EXISTS IN ITEM_MASTER',PROCESSED_IND='E'
	 WHERE NOT EXISTS (SELECT 1
	                     FROM ITEM_MASTER im
						WHERE im.ITEM=TRUNC(sg.ITEM) AND im.STATUS='A') AND sg.PROCESSED_IND='N';
    UPDATE WD_REPL_MATRIX_STG SET ERR_MSG='STORE NOT EXISTS',PROCESSED_IND='E'
     WHERE LOCATION IN (SELECT DISTINCT LOCATION
	                      FROM WD_REPL_MATRIX_STG sg
					     WHERE NOT EXISTS (SELECT STORE
					                         FROM STORE
										    WHERE STORE.STORE = sg.LOCATION))
	   AND PROCESSED_IND='N';										 
	UPDATE WD_REPL_MATRIX_STG SET ERR_MSG='PRES STOCK CANNOT BE LESS THAN ZERO',PROCESSED_IND='E'
	 WHERE PRES_STOCK < 0 AND PROCESSED_IND='N';
	UPDATE WD_REPL_MATRIX_STG SET ERR_MSG='NON-INTEGER VALUES ARE NOT ALLOWED',PROCESSED_IND='E'
	  WHERE NOT REGEXP_LIKE(PRES_STOCK, '^[0-9]+$') AND PROCESSED_IND='N';
	--UPDATE WD_REPL_MATRIX_STG SET ERR_MSG='ACTIVATE DATE CANNOT BE LESS THAN OR EQUAL TO VDATE',PROCESSED_IND='E'
	-- WHERE ACTIVATE_DATE <= (SELECT VDATE+1 FROM PERIOD) AND PROCESSED_IND='N';
   
   /* UPDATE WD_REPL_MATRIX_STG sg SET ERR_MSG='ITEM IS NOT RANGED TO STORE',PROCESSED_IND='E'
    WHERE NOT EXISTS (SELECT 1
	                    FROM ITEM_LOC il
					   WHERE il.ITEM = TRUNC(sg.ITEM)
					     AND il.loc = TRUNC(sg.LOCATION) AND il.STATUS='A') AND PROCESSED_IND='N';*/
   
   return true;
   EXCEPTION
      when OTHERS then
	   O_error_message := SQL_LIB.CREATE_MSG('PACKAGE_ERROR',
                                            SQLERRM,
                                            L_program,
                                            to_char(SQLCODE));
		return false;
   END VALIDATE_REPL_RECORDS;
-------------------------------------------------------------------------------------------------
   -- Function Name: is_valid_date
   -- Purpose:       data validation  
-------------------------------------------------------------------------------------------------
 FUNCTION is_valid_date (
    p_date_str   IN VARCHAR2,
    p_format     IN VARCHAR2
) RETURN NUMBER
IS
    v_date DATE;
BEGIN
    -- Try to convert the string to a date using the given format
    v_date := TO_DATE(p_date_str, p_format);
    RETURN 1; -- Valid date
EXCEPTION
    WHEN OTHERS THEN
        RETURN 0; -- Invalid date
END;  
-------------------------------------------------------------------------------------------------
   -- Function Name: PROCESS_UPLOADS
   -- Purpose:       Populate repl data into the repl matrix table  
-------------------------------------------------------------------------------------------------
   FUNCTION PROCESS_UPLOADS (O_error_message  IN OUT VARCHAR2
                            ,L_user           IN     VARCHAR2)
   RETURN BOOLEAN is
   L_program VARCHAR2(100) := 'PROCESS_UPLOADS';
   L_dept          VARCHAR2(4000);
   L_store         VARCHAR2(4000);
   L_item          VARCHAR2(25);
   L_pres_stock    NUMBER;
   L_activate_date DATE ;
   L_next_valid_date DATE;
   L_activate_char VARCHAR2(4000);                          
   L_next_valid_char VARCHAR2(4000);
   L_delivery_cycle NUMBER;
   L_review_day VARCHAR(15);
   L_current_dept VARCHAR2(4000);
   L_orig_activate_date DATE;
   L_error_message VARCHAR2(2000);
   L_valid BOOLEAN;
   L_cnt NUMBER :=0;
   L_processed_rows NUMBER :=0;
   L_err_cnt NUMBER :=0;
   L_usr varchar2(100) :=L_user;
   L_chk VARCHAR2(1):='T';
   L_VDATE DATE;
   L_exist VARCHAR2(1):= 'Y';
   quick_exit      EXCEPTION;
   CURSOR GET_REPL_CNT IS
     SELECT COUNT(1)
	   FROM WD_REPL_MATRIX_STG 
	  WHERE PROCESSED_IND='N';  
   CURSOR GET_REPL_ITEMS IS
     SELECT sg.ITEM,
	        sg.LOCATION,
			sg.PRES_STOCK,
			sg.ACTIVATE_DATE
	   FROM WD_REPL_MATRIX_STG sg
	  WHERE sg.PROCESSED_IND='N';
   CURSOR GET_ITEM_DEPS IS
   SELECT ITEM,DEPT
   FROM ITEM_MASTER 
   WHERE (
        INSTR(L_item, item) > 0    
        );
    CURSOR GET_STORES IS
    SELECT DISTINCT STORE
    FROM STORE
    WHERE (INSTR(L_store, TO_CHAR(STORE)) > 0
        );
   CURSOR GET_REVIEW_CYCLE IS
   SELECT TO_NUMBER(DELIVERY_CYCLE) FROM (
   SELECT DELIVERY_CYCLE, MAX(rds.start_date) OVER (PARTITION BY rds.store)
   FROM WD_REPL_DLVRY_SCHED rds
   JOIN WH w ON rds.WH = w.WH
   JOIN STORE s ON rds.store = s.store AND w.WH = w.PHYSICAL_WH
   WHERE rds.STORE = L_store);
   CURSOR GET_NEXT_VALID_REVIEW_DATE IS
   SELECT next_review_date - 1, TO_CHAR(next_review_date - 1, 'DAY') 
   FROM (SELECT next_review_date, count(*) AS row_count
         FROM repl_item_loc 
         WHERE location = L_store
         --No need to filter by department as all items are delivered on the same day
         --was cause cursor to return null --PALLD004 08/02/2023
           -- AND dept = L_dept
         GROUP BY next_review_date
         ORDER BY row_count DESC)
   WHERE rownum = 1;
   CURSOR GET_BEST_ACTIVATE_DATE IS
   SELECT FUTURE_ACTIVATES AS NEW_ACTIVATE_DATE 
   FROM (
        SELECT TRUNC(NEXT_DAY(TO_DATE(L_activate_char,'MM/DD/YYYY'),L_review_day )+((LEVEL-1)*7)) AS FUTURE_ACTIVATES 
        FROM DUAL 
        CONNECT BY LEVEL <= L_delivery_cycle)
   WHERE FUTURE_ACTIVATES IN (SELECT FUTURE_DAYS 
                              FROM(SELECT TRUNC(NEXT_DAY(TO_DATE(L_activate_char,'MM/DD/YYYY'),L_review_day )+((level-1)*7)) AS FUTURE_DAYS,
                                   ROWNUM AS MULTIPLE
                                   FROM DUAL
                                   CONNECT BY LEVEL <= 10000)
                              WHERE TRUNC(MULTIPLE/L_delivery_cycle) = MULTIPLE/L_delivery_cycle);
	CURSOR GET_ERR_COUNT IS
    SELECT COUNT(1)
	  FROM WD_REPL_MATRIX_STG
	 WHERE PROCESSED_IND IN ('N','E');
	 
	CURSOR C_ITEM_EXIST IS
	 SELECT 'Y'
	   FROM WD_REPL_MATRIX
	   WHERE ITEM=trunc(L_item)
	     AND LOCATION=L_store;
 BEGIN
   wdpr.wdpr_truncate_table('WD_REPL_MATRIX_STG');
   SELECT VDATE 
       INTO L_VDATE 
   FROM PERIOD;
   IF LOAD_REPL_MATRIX_TO_STG(O_error_message,L_usr) = FALSE then
   RETURN FALSE;
   END IF;
   L_valid := false;
   OPEN GET_REPL_CNT;
   FETCH GET_REPL_CNT INTO L_cnt;
   CLOSE GET_REPL_CNT; 
   dbms_output.put_line('Total rows: ' || L_cnt);
   IF L_cnt > 0 THEN      
      L_valid := VALIDATE_REPL_RECORDS(O_error_message);
   END IF;
   FOR REPL_REC IN GET_REPL_ITEMS LOOP
       L_store := REPL_REC.LOCATION;	   
       L_current_dept := null;
	   L_item  := REPL_REC.ITEM;
	   --IF is_valid_date(REPL_REC.ACTIVATE_DATE, 'DD-MM-YYYY')=1 THEN
	   IF is_valid_date(REPL_REC.ACTIVATE_DATE, 'YYYY-MM-DD')=1 THEN
	      L_activate_date := TO_DATE(REPL_REC.ACTIVATE_DATE, 'YYYY-MM-DD');
		  L_chk :='T';
	   ELSE	   
 	      UPDATE WD_REPL_MATRIX_STG SET ERR_MSG='ACTIVATE DATE IS INVALID FORMAT',PROCESSED_IND='E'
	         WHERE ITEM = L_item AND LOCATION = L_store AND PROCESSED_IND='N';
		  L_chk :='F';
	   END IF;	   
      --IF L_chk ='T' AND L_activate_date <= L_VDATE + 1 THEN
	   IF L_chk ='T' AND L_activate_date < L_VDATE THEN
		  --UPDATE WD_REPL_MATRIX_STG SET ERR_MSG='ACTIVATE DATE CANNOT BE LESS THAN OR EQUAL TO VDATE',PROCESSED_IND='E'
		    UPDATE WD_REPL_MATRIX_STG SET ERR_MSG='ACTIVATE DATE CANNOT BE LESS THAN VDATE',PROCESSED_IND='E'
	         WHERE ITEM = L_item AND LOCATION = L_store AND PROCESSED_IND='N';
		   L_chk :='F';	 
	   END IF;
	   L_pres_stock := REPL_REC.pres_stock;
	  IF L_chk = 'T' THEN
	   OPEN GET_ITEM_DEPS;
       FETCH GET_ITEM_DEPS INTO L_item,L_current_dept;
       CLOSE GET_ITEM_DEPS; 
        L_next_valid_date := null;
        L_delivery_cycle := null;
        L_review_day := null;    
        OPEN GET_REVIEW_CYCLE;
        FETCH GET_REVIEW_CYCLE INTO L_delivery_cycle;
        CLOSE GET_REVIEW_CYCLE;    
		--dbms_output.put_line('L_delivery_cycle' || L_delivery_cycle);
        OPEN GET_NEXT_VALID_REVIEW_DATE;
        FETCH GET_NEXT_VALID_REVIEW_DATE INTO L_next_valid_date, L_review_day;
        CLOSE GET_NEXT_VALID_REVIEW_DATE;    
        IF L_delivery_cycle > 1 AND L_activate_date <> L_next_valid_date THEN    
        L_activate_char := TO_CHAR(L_activate_date, 'MM/DD/YYYY');
        L_next_valid_char := TO_CHAR(L_next_valid_date, 'MM/DD/YYYY');  
		END IF;
		OPEN GET_BEST_ACTIVATE_DATE;
        FETCH GET_BEST_ACTIVATE_DATE INTO L_activate_date;
        CLOSE GET_BEST_ACTIVATE_DATE;   
        UPDATE WD_REPL_MATRIX_STG
        SET ACTIVATE_DATE = NVL(L_activate_date, L_orig_activate_date)
        WHERE ITEM = L_item
          AND LOCATION = L_store; 	
        L_exist := 'N';
		OPEN C_ITEM_EXIST;
		FETCH C_ITEM_EXIST INTO L_exist;
		CLOSE C_ITEM_EXIST;
		IF L_exist IS NULL THEN
		   L_exist := 'N';
		END IF;
		dbms_output.put_line(' before iam here : ' || L_exist);
		IF L_exist = 'Y' THEN		
           UPDATE WD_REPL_MATRIX
             SET ACTIVATE_DATE = L_activate_date, PRES_STOCK=L_pres_stock
		     WHERE ITEM = L_item
             AND LOCATION = L_store;
			 dbms_output.put_line('iam here : ' || L_exist);
			 
			 UPDATE WD_REPL_MATRIX_STG sg
		      SET sg.PROCESSED_IND='Y'
		     WHERE trunc(sg.ITEM) = trunc(L_item)
              AND sg.LOCATION = L_store
		      AND sg.PROCESSED_IND='N';
			  
			  L_processed_rows := L_processed_rows+1; 
			  dbms_output.put_line('Item updated : ' || L_exist);
			--L_exist :=NULL; 
		END IF;
		IF L_exist = 'N' THEN	
		IF NOT WD_REPLENISHMENT_SQL.POPULATE_MATRIX_ADD(O_error_message,
                                                   L_item,
                                                   NULL,
                                                   NULL,
                                                   L_current_dept,
                                                   NULL,
                                                   NULL,
                                                   L_store,
                                                   NULL,
												   L_usr,
                                                   NVL(L_activate_date, L_orig_activate_date)) then
		  RAISE quick_exit;
        end if;
		UPDATE WD_REPL_MATRIX
		SET PRES_STOCK=L_pres_stock
		WHERE ITEM = L_item
          AND LOCATION = L_store;
        UPDATE WD_REPL_MATRIX_STG sg
		SET sg.PROCESSED_IND='Y'
		WHERE trunc(sg.ITEM) = trunc(L_item)
          AND sg.LOCATION = L_store
		  AND sg.PROCESSED_IND='N'; 
		L_processed_rows := L_processed_rows+1; 
		END IF;
	    END IF;
       END LOOP;
    COMMIT;
	OPEN GET_ERR_COUNT;
    FETCH GET_ERR_COUNT INTO L_err_cnt;
    CLOSE GET_ERR_COUNT; 
	IF L_err_cnt > 0 THEN
	 UPDATE WD_REPL_MATRIX_STG sg
		SET sg.PROCESSED_IND='E',
		    sg.ERR_MSG='No Error re-process again'
		WHERE sg.PROCESSED_IND='N'; 
	END IF;
   dbms_output.put_line('Invalid rows: ' || L_err_cnt);
   dbms_output.put_line('Processed : ' || L_processed_rows);
   RETURN TRUE;
   EXCEPTION
      when quick_exit then
      dbms_output.put_line('Error populating: ' || O_error_message);
	  UPDATE WD_REPL_MATRIX_STG
	   SET PROCESSED_IND='E'
	   WHERE ITEM = L_item
         AND LOCATION = L_store
	     AND ERR_MSG = O_error_message; 
      when OTHERS then
	   UPDATE WD_REPL_MATRIX_STG
	   SET PROCESSED_IND='E'
	   WHERE ITEM = L_item
         AND LOCATION = L_store
	     AND ERR_MSG = O_error_message; 
		 dbms_output.put_line('Error populating in others: ' || O_error_message);
	   O_error_message := SQL_LIB.CREATE_MSG('PACKAGE_ERROR',
                                            SQLERRM,
                                            L_program,
                                            to_char(SQLCODE));
	   return false;
   END PROCESS_UPLOADS;
-------------------------------------------------------------------------------------------------
END WD_REPL_MATRIX_SQL;
