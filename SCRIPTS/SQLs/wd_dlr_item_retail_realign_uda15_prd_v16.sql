DECLARE
/***********************************************************************************
* Hassan Mwase 05/06/2010 CR0035 item retail price realignment
*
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

 
CURSOR get_next10_date_cur IS
SELECT to_char(item) item,min(trunc(action_date)) action_date
from rpm_future_retail 
where location = '999'
and trunc(action_date) > trunc(sysdate)
and price_change_display_id is not null
group by item,location
UNION
SELECT to_char(item) item,min(trunc(action_date)) action_date
from rpm_future_retail 
where location ='998'
and trunc(action_date) > trunc(sysdate)
and price_change_display_id is not null
group by item
order by 1,2;

CURSOR get_next10_price_cur(l_item rpm_future_retail.item%TYPE,
                            l_date rpm_future_retail.action_date%TYPE) IS
SELECT to_char(item) item,to_char(selling_retail) selling_retail
from rpm_future_retail 
where location in ('999','998')
and item = l_item
and trunc(action_date) = l_date
and price_change_display_id is not null;

BEGIN

FOR i IN get_next10_date_cur  LOOP

        OPEN get_next10_price_cur(i.ITEM,i.action_date);
       FETCH get_next10_price_cur INTO t_item,t_selling_retail;
	CLOSE get_next10_price_cur;

         UPDATE ITEM_MASTER@WD_RMSDAS_WMS16_DLR_LATEST.WDW.DISNEY.COM
              SET ITEM_MASTER_UDA14 = t_selling_retail,
                   ITEM_MASTER_UDA15 = UPPER(to_char(i.action_date,'YYYYMMDD'))
             WHERE Facility_id = 'PR'
	       AND item_id = t_Item;
               COMMIT;
END LOOP;

EXCEPTION
  WHEN OTHERS THEN
   --t_sqlcode  := NVL(SQLCODE, '9');
   t_errmsg := NVL(SQLERRM, 'NONE');
  INSERT INTO error_log@WD_RMSDAS_WMS16_DLR_LATEST.WDW.DISNEY.COM    (FACILITY_ID,
     ERROR_CODE,
     USER_ID,
     ERROR_TS,
     ERROR_SOURCE,
     ERROR_LOC,
     ERROR_MSG)
  VALUES
    ('PR',
     '9999',
     USER,
     SYSDATE,
     'wd_wms_item_ret_price_relign.sql',
     t_error_loc,
     t_errmsg);      
END;
/
