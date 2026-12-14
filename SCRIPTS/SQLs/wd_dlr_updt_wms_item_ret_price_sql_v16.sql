DECLARE

/***********************************************************************************
* Hassan Mwase 05/04/2010 CR0035 item retail price zone and item ticket interface
*
* Pavan Akkera 07/24/2015 Add Update for New Items price to be updated at WMS end
*                         code change track by - Correct retail discrepancy
***********************************************************************************/
 t_facility        VARCHAR2(2);
 t_found           BOOLEAN;
 t_item            VARCHAR2(25);
 t_loc             VARCHAR2(10);
 t_error_loc       VARCHAR2(100);
 t_sqlcode         NUMBER;
 t_errmsg          VARCHAR2(100);
 t_selling_retail  rpm_future_retail.selling_retail%TYPE;
 t_action_date     rpm_future_retail.action_date%TYPE;
 t_zone            rpm_future_retail.location%TYPE;

 -- Correct retail discrepancy  - Begin
 -- This cursor will retrieve items that were updated the previous day.
 CURSOR get_exception_retail_price_cur IS
 SELECT ITEM, zone_id, unit_retail 
  FROM item_zone_price 
 WHERE zone_id in ('998') and trunc(last_update_datetime) = get_vdate - 1
 ORDER BY item; 
-- Correct retail discrepancy   - End
 

CURSOR get_retail_price_cur IS
  SELECT to_char(izp.ITEM) item,izp.LAST_UPDATE_DATETIME,izp.zone_id,izp.unit_retail 
  FROM item_zone_price izp, rpm_future_retail rfr, rpm_price_change rpc
 WHERE izp.zone_id in ('999','998')
   AND trunc(izp.LAST_UPDATE_DATETIME) = get_vdate
   and izp.item = rfr.item
   and izp.zone_id = rfr.location
   and rfr.price_change_display_id = rpc.price_change_display_id 
   and reason_code not in ('86','87','105')
   order by izp.LAST_UPDATE_DATETIME;
  
CURSOR get_item_cur IS
SELECT DISTINCT to_char(izp.ITEM) item,izp.zone_id 
  FROM item_zone_price izp, rpm_future_retail rfr, rpm_price_change rpc
 WHERE izp.zone_id in ('999','998')
  --AND trunc(izp.LAST_UPDATE_DATETIME) = get_vdate
   and izp.item = rfr.item
   and izp.zone_id = rfr.location
and rfr.action_date > get_vdate
   and rfr.price_change_display_id = rpc.price_change_display_id 
   and reason_code not in ('86','87','105');

CURSOR get_dlt_item_cur IS
SELECT distinct to_char(item) item,location
from rpm_future_retail 
where location  in ('999','998')
and trunc(action_date) = get_vdate
and price_change_display_id is null;

CURSOR get_next10_date_cur(l_item rpm_future_retail.item%TYPE) IS
SELECT distinct to_char(item) item,min(trunc(action_date)) action_date
from rpm_future_retail 
where location in ('999','998')
and item =l_item
and trunc(action_date) > get_vdate
and price_change_display_id is not null
group by item;


CURSOR get_next10_price_cur(l_item rpm_future_retail.item%TYPE,
                            l_date rpm_future_retail.action_date%TYPE) IS
SELECT to_char(item) item,to_char(selling_retail) selling_retail
from rpm_future_retail 
where location in ('999','998')
and item =l_item
and trunc(action_date) =l_date
and price_change_display_id is not null;

BEGIN


-- Correct retail discrepancy  - Begin

t_error_loc := 'unit_retail Update - New Item';

FOR i IN get_exception_retail_price_cur  LOOP
     IF i.zone_id = '998' THEN 
           UPDATE ITEM_MASTER@WD_RMSDAS_WMS16_DLR_LATEST.WDW.DISNEY.COM
               SET RETAIL_PRICE = i.unit_retail,
                   ITEM_MASTER_UDA14 = NULL,
                   ITEM_MASTER_UDA15 = NULL
             WHERE Facility_id = 'PR'
	          AND item_id = i.Item
		   AND RETAIL_PRICE <> i.Unit_retail;
               COMMIT;
     END IF;
END LOOP;

-- Correct retail discrepancy  - End

t_error_loc := 'unit_retail Update ';


FOR o IN get_retail_price_cur  LOOP
     IF o.zone_id in ('998','999') THEN 
           UPDATE ITEM_MASTER@WD_RMSDAS_WMS16_DLR_LATEST.WDW.DISNEY.COM
               SET RETAIL_PRICE = o.unit_retail,
                   ITEM_MASTER_UDA14 = NULL,
                   ITEM_MASTER_UDA15 = NULL
             WHERE Facility_id = 'PR'
	       AND item_id = o.Item;
               COMMIT;
     END IF;
END LOOP;

UPDATE ITEM_MASTER@WD_RMSDAS_WMS16_DLR_LATEST.WDW.DISNEY.COM
SET ITEM_MASTER_UDA14 = NULL,
ITEM_MASTER_UDA15 = NULL
where facility_id =  'PR'
and item_master_uda14 is not null;
commit;
FOR i IN get_item_cur  LOOP
  IF i.zone_id in ('998','999') THEN 
    OPEN get_next10_date_cur(i.ITEM);
   FETCH get_next10_date_cur INTO t_item,t_action_date;
    t_found := get_next10_date_cur%FOUND;
   CLOSE get_next10_date_cur;
   
    IF t_found THEN
       OPEN get_next10_price_cur(i.ITEM,t_action_date);
       FETCH get_next10_price_cur INTO t_item,t_selling_retail;
	CLOSE get_next10_price_cur;


         UPDATE ITEM_MASTER@DLR_WMS16.DISNEY.PVT
              SET ITEM_MASTER_UDA14 = t_selling_retail,
                   ITEM_MASTER_UDA15 = UPPER(to_char(t_action_date,'YYYYMMDD'))
             WHERE Facility_id = 'PR'
	       AND item_id = t_Item;
               COMMIT;
    END IF;
END IF;
END LOOP;

FOR o IN get_dlt_item_cur  LOOP
  IF o.location in ('998','999') THEN 

    UPDATE ITEM_MASTER@WD_RMSDAS_WMS16_DLR_LATEST.WDW.DISNEY.COM
               SET ITEM_MASTER_UDA14 = NULL,
                   ITEM_MASTER_UDA15 = NULL
             WHERE Facility_id = 'PR'
	       AND item_id = o.Item;
               COMMIT;

    OPEN get_next10_date_cur(o.ITEM);
   FETCH get_next10_date_cur INTO t_item,t_action_date;
    t_found := get_next10_date_cur%FOUND;
   CLOSE get_next10_date_cur;
   
    IF t_found THEN
       OPEN get_next10_price_cur(o.ITEM,t_action_date);
       FETCH get_next10_price_cur INTO t_item,t_selling_retail;
	CLOSE get_next10_price_cur;


         UPDATE ITEM_MASTER@WD_RMSDAS_WMS16_DLR_LATEST.WDW.DISNEY.COM
              SET ITEM_MASTER_UDA14 = t_selling_retail,
                   ITEM_MASTER_UDA15 = UPPER(to_char(t_action_date,'YYYYMMDD'))
             WHERE Facility_id = 'PR'
	       AND item_id = t_Item;
               COMMIT;
    END IF;
END IF;
END LOOP;


EXCEPTION
  WHEN OTHERS THEN
    t_sqlcode  := NVL(SQLCODE, 0);
   t_errmsg := NVL(SQLERRM, 'NONE');
  INSERT INTO error_log@WD_RMSDAS_WMS16_DLR_LATEST.WDW.DISNEY.COM
    (FACILITY_ID,
     ERROR_CODE,
     USER_ID,
     ERROR_TS,
     ERROR_SOURCE,
     ERROR_LOC,
     ERROR_MSG)
  VALUES
    ('PR',
     t_sqlcode,
     USER,
     SYSDATE,
     'wd_updt_wms_item_ret_price_sql',
     t_error_loc,
     t_errmsg);
END;
/
