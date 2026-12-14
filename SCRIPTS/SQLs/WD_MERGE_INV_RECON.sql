create or replace PROCEDURE WD_MERGE_INV_RECON (
    i_inventory IN JSON_OBJECT_T --JSON Message from inventory reconciliation ORDS service
)
AS
L_program 		VARCHAR2(64)   := 'WD_MERGE_INV_RECON';
l_item_number   VARCHAR2(25); 	
l_status 		VARCHAR2(30);		
l_stock_on_hand NUMBER; 
l_warehouse_id  NUMBER;  
l_create_date   VARCHAR2(30);
l_date_check	NUMBER;
ERROR_BAD_DATE  EXCEPTION;
O_error_message	 VARCHAR2(4000);	
BEGIN
	logger.log('Parsing inventory JSON');
	
	l_item_number 	:= i_inventory.get_String('itemNumber');     
	l_status 		:= i_inventory.get_String('status'); 
	l_stock_on_hand := i_inventory.get_Number('stockOnHand');	
	l_warehouse_id  := i_inventory.get_Number('warehouseId'); 	
	l_create_date	:=  REPLACE(SUBSTR(i_inventory.get_String('createDate'), 1, 19), 'T', ' ');	
	
	--VALIDATING IF DATE IS CORRECTLY FORMATED
	l_date_check := VALIDATE_CONVERSION(l_create_date AS DATE, 'YYYY-MM-DD HH24:MI:SS');
	
	IF l_date_check = 1 THEN 
	logger.log('Merging data into WD_WMS_INV_BAL table');
	MERGE INTO WD_WMS_INV_BAL t
	USING (
	SELECT 
		 l_item_number AS ITEM    
		,l_status AS STATUS 		
		,l_stock_on_hand AS TOTAL_QUANTITY 
		,l_warehouse_id AS DC_ID  
		,TO_DATE(l_create_date, 'YYYY-MM-DD HH24:MI:SS') AS INVENTORY_DATE  
	FROM DUAL) s
	ON (s.ITEM = t.ITEM AND s.DC_ID = t.DC_ID AND TRUNC(s.INVENTORY_DATE) = TRUNC(t.INVENTORY_DATE))
	WHEN NOT MATCHED THEN 
		INSERT (t.DC_ID, t.INVENTORY_DATE, t.ITEM, t.TOTAL_QUANTITY)
		VALUES (s.DC_ID, s.INVENTORY_DATE, s.ITEM, s.TOTAL_QUANTITY)
	WHEN MATCHED THEN 
		UPDATE
			SET t.TOTAL_QUANTITY = t.TOTAL_QUANTITY + s.TOTAL_QUANTITY;
				
	COMMIT;
	
	logger.log('Merging data into WD_WMS_INV_STATUS table');
	
	MERGE INTO WD_WMS_INV_STATUS t
	USING (
	SELECT 
		 l_item_number AS ITEM    
		,l_status AS STATUS 		
		,l_stock_on_hand AS TOTAL_QUANTITY 
		,l_warehouse_id AS DC_ID  
		,TO_DATE(l_create_date, 'YYYY-MM-DD HH24:MI:SS') AS INVENTORY_DATE  
	FROM DUAL) s
	ON (s.ITEM = t.ITEM AND s.DC_ID = t.DC_ID AND s.STATUS = t.STATUS  AND TRUNC(s.INVENTORY_DATE) = TRUNC(t.INVENTORY_DATE))
	WHEN NOT MATCHED THEN 
		INSERT (t.DC_ID, t.INVENTORY_DATE, t.ITEM, t.TOTAL_QUANTITY, t.STATUS)
		VALUES (s.DC_ID, s.INVENTORY_DATE, s.ITEM, s.TOTAL_QUANTITY, s.STATUS)
	WHEN MATCHED THEN 
		UPDATE
			SET t.TOTAL_QUANTITY = s.TOTAL_QUANTITY;
				
	COMMIT;
	
	ELSE 
	
	RAISE ERROR_BAD_DATE;
	
	END IF;
	
EXCEPTION
   when ERROR_BAD_DATE then
            logger.log(L_program || ': Exception - Create date in the wrong format' );
            RAISE;
   when others then
            logger.log(L_program || ': Exception ' || SQLCODE || ' - ' || SQLERRM ||
                             ', Trace=' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE);
            RAISE;
END;
