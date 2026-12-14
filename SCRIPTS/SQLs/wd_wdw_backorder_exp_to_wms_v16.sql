DECLARE

/***********************************************************************************
* David Greene 05/24/2011 - Backorder Interface to WMS 
*
***********************************************************************************/
 t_facility        VARCHAR2(2);
 t_found           BOOLEAN;
 t_item            VARCHAR2(25);
 t_loc             VARCHAR2(10);
 t_error_loc       VARCHAR2(100);
 t_sqlcode         NUMBER;
 t_errmsg          VARCHAR2(100);

CURSOR get_backorder_qty IS
SELECT physical_wh AS WH, item AS ITEM_ID, (raw_need - rounded_need) AS BACKORDER_QTY,
 CASE WHEN count(*) > 1 THEN 'MULTI' ELSE TO_CHAR(min(order_no)) END AS NEXT_PO_NBR,
 SUM(next_qty) AS NEXT_PO_QTY, not_after_date AS NEXT_PO_DATE, all_qty_on_order AS TOTAL_PO_QTY 
FROM (
SELECT rr.item,
       rr.physical_wh,
       round(rr.rms_needed) raw_need,
       rr.rms_ordered rounded_need,
       rr.wh_soh,
       oh1.order_no,
       oh1.qty_ordered next_qty,
       oh1.not_after_date,
       oh2.qty_ordered all_qty_on_order
  FROM (
        SELECT a.item, 
               wh.physical_wh, 
               SUM(a.raw_roq) rms_needed, 
               SUM(a.prescale_roq) rms_ordered,
               SUM(CASE WHEN a.raw_roq > 0 AND a.prescale_roq = 0 THEN a.raw_roq ELSE 0 END) partial_rms_needed,
               ils.wh_soh
          FROM repl_results a
          JOIN wh ON (a.source_wh = wh.wh)
          JOIN (SELECT item, location
                  FROM repl_item_loc
            CROSS JOIN period
                 WHERE activate_date <= vdate 
                   AND vdate < NVL(deactivate_date, vdate + 1)) ril ON (a.item = ril.item AND a.location = ril.location)
          JOIN (SELECT item,
                       physical_wh,
                       SUM(GREATEST(stock_on_hand,0) + GREATEST(in_transit_qty,0) - GREATEST(non_sellable_qty,0)) wh_soh
                  FROM item_loc_soh
                  JOIN wh ON (loc = wh)
              GROUP BY item, physical_wh) ils ON (ils.item = a.item and ils.physical_wh = wh.physical_wh)
         WHERE (a.item, a.location, a.repl_date) 
            IN (SELECT item,
                       location,
                       LAST_VALUE(repl_date) OVER (PARTITION BY item, location ORDER BY item, location, repl_date ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING) last_date
                  FROM repl_results
            CROSS JOIN period
                 WHERE repl_date > vdate - 8)
      GROUP BY a.item, wh.physical_wh, ils.wh_soh
       ) rr
LEFT JOIN (
        SELECT ol.item, 
               wh.physical_wh,
               oh.order_no,
               oh.not_after_date,
               SUM(ol.qty_ordered) qty_ordered
          FROM ordhead oh
          JOIN ordloc ol ON (oh.order_no = ol.order_no)
          JOIN wh ON (ol.location = wh.wh)
          JOIN (SELECT oh.order_no,
                       ol.item,
                       ol.location,
                       FIRST_VALUE(not_after_date) OVER (PARTITION BY ol.item, ol.location ORDER BY not_after_date ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING) first_date,
                       not_after_date
                  FROM ordhead oh
                  JOIN ordloc ol ON (oh.order_no = ol.order_no)
            CROSS JOIN period
                 WHERE not_after_date <= vdate + 30
                   AND not_after_date >  vdate
                   AND status = 'A') oh_dt ON (oh.order_no = oh_dt.order_no AND ol.item = oh_dt.item AND ol.location = oh_dt.location AND oh.not_after_date = oh_dt.first_date)
      GROUP BY oh.order_no, ol.item, wh.physical_wh, oh.not_after_date
       ) oh1 ON (rr.item = oh1.item AND rr.physical_wh = oh1.physical_wh)
LEFT JOIN (
        SELECT ol.item, 
               wh.physical_wh,
               SUM(ol.qty_ordered) - SUM(NVL(ol.qty_received,0)) qty_ordered
          FROM ordhead oh
          JOIN ordloc ol ON (oh.order_no = ol.order_no)
          JOIN wh ON (ol.location = wh.wh)
    CROSS JOIN period
         WHERE not_after_date >  vdate - 7
           AND status = 'A'
      GROUP BY ol.item, wh.physical_wh
       ) oh2 ON (rr.item = oh2.item AND rr.physical_wh = oh2.physical_wh)
 WHERE rr.partial_rms_needed > 0
    OR (    rr.rms_needed > rr.rms_ordered
        AND rr.rms_ordered > 0
        AND rr.rms_needed > rr.wh_soh)
ORDER BY 2, 1) a
GROUP BY physical_wh, item, (raw_need - rounded_need), not_after_date, all_qty_on_order;

BEGIN
t_error_loc := 'trun_backorder_tbl';

WDPR.trunc_backorder@WD_RMSDAS_WMS16_WDW_LATEST.WDW.DISNEY.COM();

t_error_loc := 'get_backorder_qty';

FOR o IN get_backorder_qty LOOP
		IF o.WH = '200' THEN 
     		INSERT INTO WDPR.WD_BACKORDER@WD_RMSDAS_WMS16_WDW_LATEST.WDW.DISNEY.COM
             VALUES(o.ITEM_ID, o.BACKORDER_QTY, o.NEXT_PO_NBR, o.NEXT_PO_QTY, o.NEXT_PO_DATE, o.TOTAL_PO_QTY);
               COMMIT; 
     END IF;
END LOOP;

EXCEPTION
  WHEN OTHERS THEN
    t_sqlcode  := NVL(SQLCODE, 0);
    t_errmsg := NVL(SQLERRM, 'NONE');

  INSERT INTO error_log@WD_RMSDAS_WMS16_WDW_LATEST.WDW.DISNEY.COM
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
     'wd_backorder_exp_to_wms',
     t_error_loc,
     t_errmsg);        
END;
/
