DECLARE
/***********************************************************************************
* Hassan Mwase 05/18/2010 CR0035 item ticket update
*
***********************************************************************************/
 t_facility       VARCHAR2(2);
 t_found          BOOLEAN;
 t_loc            VARCHAR2(10);
 t_error_loc      VARCHAR2(100);
 t_sqlcode        NUMBER;
 t_errmsg         VARCHAR2(100);
 t_item           item_ticket.item%TYPE;
 t_ticket_type    item_ticket.ticket_type_id%TYPE;
 t_row_id         rowid;
 t_vitem          item_ticket.item%TYPE;
 t_print_id       VARCHAR(1);


CURSOR get_dlritem_ticket_cur IS
SELECT distinct item
  FROM item_ticket
 WHERE to_char(item) in (SELECT item_id from ITEM_MASTER@WD_RMSDAS_WMS16_DLR_LATEST.WDW.DISNEY.COM
  WHERE Facility_id = 'PR'
  and TICKET_TYPE is null);

CURSOR get_ticket_type_cur(l_item  item_ticket.item%TYPE) IS
SELECT to_char(item) item,ticket_type_id,NVL(print_on_pc_ind,'N'),rowid 
  FROM item_ticket
 WHERE item = l_item
 AND rownum < 2
ORDER BY item,rowid;


BEGIN
  
  t_error_loc := 'when updating';
FOR i IN  get_dlritem_ticket_cur LOOP
 OPEN get_ticket_type_cur(i.item);
 FETCH get_ticket_type_cur INTO t_item,t_ticket_type,t_print_id,t_row_id;
 t_found := get_ticket_type_cur%FOUND;
 CLOSE get_ticket_type_cur;
  IF t_found THEN
	    UPDATE ITEM_MASTER@WD_RMSDAS_WMS16_DLR_LATEST.WDW.DISNEY.COM
               SET TICKET_TYPE = t_ticket_type
             WHERE Facility_id = 'PR'
	       AND item_id = t_item;
  COMMIT;

  END IF;
 
END LOOP;
  
EXCEPTION
  WHEN OTHERS THEN
   t_sqlcode := NVL(SQLCODE, 0);
   t_errmsg  := NVL(SQLERRM, 'NONE');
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
     'wd_wms_item_tkt_type_realign',
     t_error_loc,
     t_errmsg ); 
   
COMMIT;      
END;
/