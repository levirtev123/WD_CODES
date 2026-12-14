#----------------------------------------------------------
# Name:        DLR WMS Item ticket update
# Description: Updates item ticket on WMS database from RMS
# 


#!/bin/ksh
# wd_wdw_wms_item_ticket.ksh

#usage

sqlplus -s $UP << EOF

whenever sqlerror exit 1

DECLARE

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



CURSOR get_item_ticket_cur IS
SELECT item
  FROM item_ticket
 WHERE TRUNC(last_update_datetime) = TRUNC(SYSDATE) - 1;

CURSOR get_ticket_type_cur(l_item  item_ticket.item%TYPE) IS
SELECT to_char(item) item,ticket_type_id
  FROM item_ticket
 WHERE item = l_item
 AND rownum < 2
ORDER BY item,rowid;


BEGIN
  
t_error_loc := 'when updating';
FOR i IN  get_item_ticket_cur 
LOOP
   OPEN get_ticket_type_cur(i.item);
   FETCH get_ticket_type_cur 
    INTO t_item,t_ticket_type;
   t_found := get_ticket_type_cur%FOUND;
   CLOSE get_ticket_type_cur;
   IF t_found 
   THEN
	  UPDATE ITEM_MASTER@WD_WDPR_WMS16_DLR.WDW.DISNEY.COM
         SET TICKET_TYPE = t_ticket_type
       WHERE Facility_id = 'PR'
	     AND item_id = t_item;
    END IF;
END LOOP;
COMMIT;
EXCEPTION
  WHEN OTHERS THEN
   t_sqlcode := NVL(SQLCODE, 0);
   t_errmsg  := NVL(SQLERRM, 'NONE');
  INSERT INTO error_log@WD_WDPR_WMS16_DLR.WDW.DISNEY.COM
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

EOF

exit $?
