create or replace PACKAGE BODY      WD_ORDER_MODEL_SQL as

RECORD_LOCKED     EXCEPTION;
PRAGMA            EXCEPTION_INIT(Record_Locked, -54);

-- =======================
-- PRIVATE: HANDLE_ERRORS
-- =======================
-------------------------------------------------------------------------
-- Bill C
-- Changed all RTK_ERRORS.RTK_TEXT to VARCHAR2
-- Changes all RMS table %TYPE references to WD*%TYPEs
-------------------------------------------------------------------------
---------------------------------------------------------------------------------------------------
-- Name:
-- Purpose:
-- Module:      WD_ORDER_MODEL_SQL
-- Description: WD_ORDER_MODEL_SQL
--
-- Change History:
-- Version Date       Developer     Issue        Description
-- ======= =========  ===========   ===========  ===================================================
-- 1.01    22-Apr-25  Suresh S      RITM8895234  ROAR PO Too Short Earliest Ship Date
-- 1.02    17-Feb-26  Suresh S      RITM9834132  DCL-Singapore- BOH should be rolled into 14008702 ( loclist --  700001), instead of 201 
----------------------------------------------------------------------------------------------------
-- =======================
   PROCEDURE HANDLE_ERRORS(O_status_code      IN OUT   VARCHAR2,
                           IO_error_message   IN OUT   VARCHAR2,
                           I_cause            IN       VARCHAR2,
                           I_program          IN       VARCHAR2) IS

      L_program VARCHAR2(50) := 'WD_ORDER_MODEL_SQL.HANDLE_ERRORS';

   BEGIN

      API_LIBRARY.HANDLE_ERRORS(O_status_code,
                                IO_error_message,
                                I_cause,
                                I_program);
   EXCEPTION
      when OTHERS then
         IO_error_message := SQL_LIB.CREATE_MSG('PACKAGE_ERROR',
                                                SQLERRM,
                                                L_program,
                                                TO_CHAR(SQLCODE));

         API_LIBRARY.HANDLE_ERRORS(O_status_code,
                                   IO_error_message,
                                   API_LIBRARY.FATAL_ERROR,
                                   L_program);

   END HANDLE_ERRORS;

-------------------------------------------------------------------------------
   -- Bill C
   -- new function to get order number using web service
   -- TODO :remove from this package to seperate function as this will be used
   -- in other area
--------------------------------------------------------------------------------
  FUNCTION GET_ORDER_NUMBER ( O_error_message           IN OUT   VARCHAR2,
                              I_primary_repl_supplier   IN       SUPS.SUPPLIER%TYPE,
                              O_order_no                   OUT   ORDHEAD.ORDER_NO%TYPE)
   RETURN BOOLEAN IS

   L_main_envelope   VARCHAR2(4000);
   L_envelope        VARCHAR2(4000);
   L_xml             XMLTYPE;
   L_url             wd_api_connection.url_host%TYPE;
   L_connection_row  wd_api_connection%ROWTYPE;
   I_Qty             VARCHAR2(10);
   I_ExpDt           VARCHAR2(10);
   L_message         VARCHAR2(2500);
   L_operation       wd_api_operation.operation%TYPE := 'preIssueOrderNumber';
   L_operation_row   wd_api_operation%ROWTYPE;
   L_xpath           wd_api_operation.xpath_val_1%TYPE;
   L_xpath_collection_size wd_api_operation.xpath_collection_size%TYPE;
   L_out_namespace   wd_api_operation.out_namespace_list%TYPE;
   L_num_values      PLS_INTEGER;
   ERROR_IN_API      EXCEPTION;

BEGIN

   -- Parameters to be passed to API
   I_Qty := '1';
   I_ExpDt := '1';

   L_url := wd_api_connection_sql.get_url('RMS', 'rms-PurchaseOrderManagementService');
   L_connection_row := wd_api_connection_sql.get_connection_row('RMS');
   L_operation_row := wd_api_connection_sql.get_operation_row('RMS', 'rms-PurchaseOrderManagementService', L_operation);
   L_main_envelope := wd_api_connection_sql.get_envelope('RMS', 'rms-PurchaseOrderManagementService', L_operation);

   -- Update the envelope, setting the parameters to be included.
   L_envelope := REPLACE(REPLACE(REPLACE(
                         L_main_envelope,
                         '~PARM_1~', I_primary_repl_supplier),
                         '~PARM_2~', I_qty),
                         '~PARM_3~', I_ExpDt);

   -- Make Cloud API call
   L_xml := apex_web_service.make_request(p_url => L_url, p_action => L_operation, p_envelope => L_envelope);

   -- Check for error message in XML returned by call. An error here was raised by the call, and is generally due to business errors (e.g. invalid supplier number)
   O_error_message := apex_web_service.parse_xml(p_xml => L_xml,
                                           p_xpath => L_connection_row.xpath_error,
                                           p_ns => L_connection_row.error_namespace_list );
   IF O_error_message IS NOT NULL THEN
      RAISE ERROR_IN_API;
      RETURN FALSE;
   END IF;

   IF L_operation_row.xpath_collection_size IS NULL THEN
      -- This operation always has a single return value, so there is no collection size to retrieve, and we will not loop through the XML to get all the values
      L_message := apex_web_service.parse_xml(p_xml => L_xml,
                                              p_xpath => L_operation_row.xpath_val_1,
                                              p_ns => L_operation_row.out_namespace_list );
      dbms_output.put_line('Return Value: ' || L_message);
   ELSE
      -- This operation may return multiple values
      L_num_values := apex_web_service.parse_xml(p_xml => L_xml,
                                              p_xpath => L_operation_row.xpath_collection_size,
                                              p_ns => L_operation_row.out_namespace_list );
      FOR i IN 1..L_num_values LOOP
         L_message := apex_web_service.parse_xml(p_xml => L_xml,
                                                 p_xpath => REPLACE(L_operation_row.xpath_val_1, '~COLLECTION_VAL~', TO_CHAR(i)),
                                                 p_ns => L_operation_row.out_namespace_list );
         dbms_output.put_line('Return value ' || TO_CHAR(i) || ' of ' || TO_CHAR(L_num_values) || ': ' || L_message);
         O_order_no := L_message;
      END LOOP;
   END IF;
   RETURN TRUE;

exception
   when ERROR_IN_API then
      dbms_output.put_line('Error in API: ' || O_error_message);
   when others then
      dbms_output.put_line('error: ' || SQLERRM);
    RETURN FALSE;
END GET_ORDER_NUMBER;

--------------------------------------------------------------------------------
-- GET_SOH
--------------------------------------------------------------------------------
FUNCTION GET_SOH(O_error_message          IN OUT VARCHAR2,
                 O_soh                    IN OUT WD_FILL_RATE.PRES_STOCK%TYPE,
                 O_inbound                IN OUT WD_FILL_RATE.PRES_STOCK%TYPE,
                 O_all_inbound            IN OUT WD_FILL_RATE.PRES_STOCK%TYPE,
                 I_item                   IN     WD_FILL_RATE.ITEM%TYPE,
                 I_loc                    IN     WD_FILL_RATE.LOC%TYPE,
                 I_chain                  IN     WD_FILL_RATE.CHAIN%TYPE,
                 I_stock_category         IN     WD_FILL_RATE.STOCK_CATEGORY%TYPE,
                 I_eow_date               IN     DATE)
RETURN BOOLEAN IS

   L_program              VARCHAR2(64)   := 'WD_ORDER_MODEL_SQL.GET_SOH';
   L_loc_soh              WD_FILL_RATE.PRES_STOCK%TYPE;
   L_pack_comp_soh        WD_FILL_RATE.PRES_STOCK%TYPE;
   L_in_transit_qty       WD_FILL_RATE.PRES_STOCK%TYPE;
   L_pack_comp_intran     WD_FILL_RATE.PRES_STOCK%TYPE;
   L_tsf_reserved_qty     WD_FILL_RATE.PRES_STOCK%TYPE;
   L_pack_comp_resv       WD_FILL_RATE.PRES_STOCK%TYPE;
   L_tsf_expected_qty     WD_FILL_RATE.PRES_STOCK%TYPE;
   L_pack_comp_exp        WD_FILL_RATE.PRES_STOCK%TYPE;
   L_rtv_qty              WD_FILL_RATE.PRES_STOCK%TYPE;
   L_non_sellable_qty     WD_FILL_RATE.PRES_STOCK%TYPE;
   L_wip_qty              WD_FILL_RATE.PRES_STOCK%TYPE;
   L_customer_resv        WD_FILL_RATE.PRES_STOCK%TYPE;
   L_customer_backorder   WD_FILL_RATE.PRES_STOCK%TYPE;
   L_pack_comp_cust_resv  WD_FILL_RATE.PRES_STOCK%TYPE;
   L_pack_comp_cust_back  WD_FILL_RATE.PRES_STOCK%TYPE;
   L_inbound              WD_FILL_RATE.PRES_STOCK%TYPE;
   L_loc_flag			        VARCHAR2(1);


-- Get list of locations (stores and warehouses) at the passed-in warehouse. Stores
-- that are cross-docked should not be included, since their inventory will not
-- be replenished from the warehouse (directly) and so are not relevant to this
-- process.
   CURSOR c_get_locations (CI_item   WD_FILL_RATE.ITEM%TYPE,
                           CI_loc    WD_FILL_RATE.LOC%TYPE) is
      SELECT il.loc,
             il.loc_type
        FROM item_loc il
   LEFT JOIN (SELECT store, wh
                FROM wd_fill_rate_store
        NATURAL JOIN store_hierarchy
                JOIN wh ON (chain = org_hier_value)
               WHERE repl_ind = 'Y'
           UNION ALL
             (SELECT wh, wh
                FROM wh )
                 ) frs ON (il.loc = frs.store)
   LEFT JOIN (SELECT ril.location, ril.source_wh
                FROM repl_item_loc ril
          CROSS JOIN period
               WHERE period.vdate >= ril.activate_date
                 AND period.vdate < NVL(ril.deactivate_date, period.vdate + 1)
                 AND ril.item = CI_item
                 ) ril ON (il.loc = ril.location)
        WHERE il.item = CI_item
          AND il.status = 'A'
          AND COALESCE(ril.source_wh, il.source_wh, frs.wh) IN (SELECT wh
                                                                  FROM wh
                                                                 WHERE physical_wh IN (SELECT physical_wh
                                                                                         FROM wh
                                                                                        WHERE wh = CI_loc)
                                                                   AND stockholding_ind = 'Y')
MINUS
      SELECT loc,
             'S'
        FROM wd_fill_rate
  CROSS JOIN period
       WHERE item = CI_item
         AND stock_category = 'X'
         AND vdate >= activate_date AND vdate < NVL(deactivate_date, vdate + 1);

      cursor C_ON_ORDER_ITEM (CI_item        WD_FILL_RATE.ITEM%TYPE,
                              CI_loc         WD_FILL_RATE.LOC%TYPE,
                              CI_loc_type    ORDLOC.LOC_TYPE%TYPE,
                              CI_date        DATE) is
         select greatest(nvl(sum(l.qty_ordered - nvl(l.qty_received,0)),0), 0)
           from ordhead h
           join ordloc l on (h.order_no = l.order_no)
      left join alloc_header a on (h.order_no = a.order_no)
          where l.item = CI_item
            and (   (CI_loc_type = 'S' and l.location = nvl(CI_loc, l.location))
                 or (CI_loc_type = 'W' and l.location IN (SELECT wh
                                                            FROM wh
                                                           WHERE physical_wh IN (SELECT physical_wh
                                                                                   FROM wh
                                                                                  WHERE wh = CI_loc)
                                                             AND stockholding_ind = 'Y')))
            and l.loc_type = CI_loc_type
            and h.status = 'A'
            and l.qty_ordered > nvl(l.qty_received,0)
            and (h.not_after_date <= CI_date  or (CI_date is NULL))
            and h.include_on_order_ind = 'Y'
            and a.alloc_no is NULL;

      cursor C_GET_ALLOC_IN_ITEM (CI_item   WD_FILL_RATE.ITEM%TYPE,
                                  CI_loc    WD_FILL_RATE.LOC%TYPE,
                                  CI_date   DATE) is
         select GREATEST(NVL(SUM(d.qty_allocated - NVL(d.qty_transferred,0)),0), 0)
           from alloc_detail d,
                alloc_header h
          where h.item = CI_item
            and d.alloc_no = h.alloc_no
            and h.status in ('A', 'R')
            and d.qty_allocated > NVL(d.qty_transferred,0)
            and d.to_loc = CI_loc
            and d.to_loc_type = 'S'
            and (exists (select 'x'
                           from ordhead o
                          where o.order_no = h.order_no
                            and o.status in ('A', 'C')
                            and NVL(CI_date, o.not_after_date) >= o.not_after_date
                            and o.include_on_order_ind = 'Y'));

      cursor C_GET_WIP_QTY (CI_item      WD_FILL_RATE.ITEM%TYPE,
                            CI_loc       WD_FILL_RATE.LOC%TYPE,
                            CI_loc_type  VARCHAR2) is
         select NVL(SUM(isq.qty),0)
           from inv_status_qty isq
          where isq.item = CI_item
-- ************** Bill C - 8/12/18 - WIP code changed to 99 for v16
           -- and isq.inv_status = 2
            and isq.inv_status = 99
            and isq.loc_type = CI_loc_type
            and isq.location = CI_loc;

      cursor C_GET_INV_QTY (CI_item      WD_FILL_RATE.ITEM%TYPE,
                            CI_loc       WD_FILL_RATE.LOC%TYPE,
                            CI_loc_type  ITEM_LOC.LOC_TYPE%TYPE) is
         select NVL(SUM(ils.stock_on_hand),0),
                NVL(SUM(ils.in_transit_qty),0),
                NVL(SUM(ils.non_sellable_qty),0)
           from item_loc_soh ils
          where ils.item = CI_item
            and ils.loc_type = CI_loc_type

            and ils.loc = CI_loc
         /* v1.02 start - execludes the DCG Store */			
			and ils.loc not in (select location
                                  from loc_list_detail
                                 where loc_list=(select dcl_sg_str_loc_list 
								                  from wd_system_options));
			
	  cursor C_GET_SG_DCL_INV_QTY (CI_item      WD_FILL_RATE.ITEM%TYPE,
                                   CI_loc       WD_FILL_RATE.LOC%TYPE,
                                   CI_loc_type  ITEM_LOC.LOC_TYPE%TYPE) is
         select NVL(SUM(ils.stock_on_hand),0),
                NVL(SUM(ils.in_transit_qty),0),
                NVL(SUM(ils.non_sellable_qty),0)
           from item_loc_soh ils
          where ils.item = CI_item
            and ils.loc_type = CI_loc_type		
            and ils.loc = CI_loc			
			and ils.loc in (select location
                              from loc_list_detail
                             where loc_list=(select dcl_sg_str_loc_list 
								               from wd_system_options))	;
							 
	   cursor C_CHK_SG_DCL(CI_loc   WD_FILL_RATE.LOC%TYPE) is
			select 'Y'
              from loc_list_detail
			 where loc_list =(select dcl_sg_str_loc_list 
								from wd_system_options)
			   and location=CI_loc;						 
							 
		/* --v1.02 end - inventory roll up DCG Store */

 
BEGIN

   if I_stock_category = 'W' then

      O_soh := 0;
      for C_rec in C_get_locations(I_item, I_loc) loop
         open C_GET_INV_QTY(I_item, C_rec.loc, C_rec.loc_type);
         fetch C_GET_INV_QTY into L_loc_soh, L_in_transit_qty, L_non_sellable_qty;
         close C_GET_INV_QTY;
         open C_GET_WIP_QTY(I_item, C_rec.loc, C_rec.loc_type);
         fetch C_GET_WIP_QTY into L_wip_qty;
         close C_GET_WIP_QTY;

         O_soh := O_soh + GREATEST(0, GREATEST(NVL(L_loc_soh,          0) ,0)
                                    + GREATEST(NVL(L_in_transit_qty,   0), 0)
                                    - GREATEST(NVL(L_non_sellable_qty, 0), 0)
                                    + GREATEST(NVL(L_wip_qty,          0), 0)
                                   );

dbms_output.put_line(C_rec.loc || ': soh = ' || L_loc_soh || ', running soh = ' || O_soh);
      end loop;

      SQL_LIB.SET_MARK('OPEN', 'C_ON_ORDER_ITEM', 'ORDHEAD, ORDLOC', 'item=' || I_item || ',loc=' || I_loc || ',date=' || to_char(I_eow_date,'YYYYMMDD'));
      open C_ON_ORDER_ITEM(I_item, I_loc, 'W', I_eow_date);
      SQL_LIB.SET_MARK('FETCH', 'C_ON_ORDER_ITEM', 'ORDHEAD, ORDLOC', 'item=' || I_item || ',loc=' || I_loc || ',date=' || to_char(I_eow_date,'YYYYMMDD'));
      fetch C_ON_ORDER_ITEM into O_inbound;
      SQL_LIB.SET_MARK('CLOSE', 'C_ON_ORDER_ITEM', 'ORDHEAD, ORDLOC', 'item=' || I_item || ',loc=' || I_loc || ',date=' || to_char(I_eow_date,'YYYYMMDD'));
      close C_ON_ORDER_ITEM;

      SQL_LIB.SET_MARK('OPEN', 'C_ON_ORDER_ITEM', 'ORDHEAD, ORDLOC', 'item=' || I_item || ',loc=' || I_loc || ',date=NULL');
      open C_ON_ORDER_ITEM(I_item, I_loc, 'W', NULL);
      SQL_LIB.SET_MARK('FETCH', 'C_ON_ORDER_ITEM', 'ORDHEAD, ORDLOC', 'item=' || I_item || ',loc=' || I_loc || ',date=NULL');
      fetch C_ON_ORDER_ITEM into O_all_inbound;
      SQL_LIB.SET_MARK('CLOSE', 'C_ON_ORDER_ITEM', 'ORDHEAD, ORDLOC', 'item=' || I_item || ',loc=' || I_loc || ',date=NULL');
      close C_ON_ORDER_ITEM;

   else  ---all other stock categories

   
     /* v1.02 start - check store is DCL? */
      open C_CHK_SG_DCL(I_loc);
	  FETCH C_CHK_SG_DCL into L_loc_flag;
	  close C_CHK_SG_DCL;
	  
	  if L_loc_flag = 'Y' then
	     open C_GET_SG_DCL_INV_QTY(I_item, I_loc, 'S');
         fetch C_GET_SG_DCL_INV_QTY into L_loc_soh, L_in_transit_qty, L_non_sellable_qty;
         close C_GET_SG_DCL_INV_QTY;
      else  
     /* v1.02 end - check store is DCL? */  
         open C_GET_INV_QTY(I_item, I_loc, 'S');
         fetch C_GET_INV_QTY into L_loc_soh, L_in_transit_qty, L_non_sellable_qty;
         close C_GET_INV_QTY;
       end if;

      O_soh := GREATEST(0, GREATEST(L_loc_soh, 0) + GREATEST(NVL(L_in_transit_qty, 0), 0) - GREATEST(L_non_sellable_qty, 0));

      L_inbound := 0;
      SQL_LIB.SET_MARK('OPEN', 'C_ON_ORDER_ITEM', 'ORDHEAD, ORDLOC', 'item=' || I_item || ',loc=' || I_loc || ',date=' || to_char(I_eow_date,'YYYYMMDD'));
      open C_ON_ORDER_ITEM(I_item, I_loc, 'S', I_eow_date);
      SQL_LIB.SET_MARK('FETCH', 'C_ON_ORDER_ITEM', 'ORDHEAD, ORDLOC', 'item=' || I_item || ',loc=' || I_loc || ',date=' || to_char(I_eow_date,'YYYYMMDD'));
      fetch C_ON_ORDER_ITEM into L_inbound;
      SQL_LIB.SET_MARK('CLOSE', 'C_ON_ORDER_ITEM', 'ORDHEAD, ORDLOC', 'item=' || I_item || ',loc=' || I_loc || ',date=' || to_char(I_eow_date,'YYYYMMDD'));
      close C_ON_ORDER_ITEM;

      SQL_LIB.SET_MARK('OPEN', 'C_GET_ALLOC_IN_ITEM', 'ALLOC_DETAIL, ALLOC_HEADER', 'item=' || I_item || ',loc=' || I_loc || ',date=' || to_char(I_eow_date,'YYYYMMDD'));
      open C_GET_ALLOC_IN_ITEM(I_item, I_loc, I_eow_date);
      SQL_LIB.SET_MARK('FETCH', 'C_GET_ALLOC_IN_ITEM', 'ALLOC_DETAIL, ALLOC_HEADER', 'item=' || I_item || ',loc=' || I_loc || ',date=' || to_char(I_eow_date,'YYYYMMDD'));
      fetch C_GET_ALLOC_IN_ITEM into O_inbound;
      SQL_LIB.SET_MARK('CLOSE', 'C_GET_ALLOC_IN_ITEM', 'ALLOC_DETAIL, ALLOC_HEADER', 'item=' || I_item || ',loc=' || I_loc || ',date=' || to_char(I_eow_date,'YYYYMMDD'));
      close C_GET_ALLOC_IN_ITEM;

      O_inbound := O_inbound + L_inbound;

      L_inbound := 0;
      SQL_LIB.SET_MARK('OPEN', 'C_ON_ORDER_ITEM', 'ORDHEAD, ORDLOC', 'item=' || I_item || ',loc=' || I_loc || ',date=' || to_char(I_eow_date,'YYYYMMDD'));
      open C_ON_ORDER_ITEM(I_item, I_loc, 'S', NULL);
      SQL_LIB.SET_MARK('FETCH', 'C_ON_ORDER_ITEM', 'ORDHEAD, ORDLOC', 'item=' || I_item || ',loc=' || I_loc || ',date=' || to_char(I_eow_date,'YYYYMMDD'));
      fetch C_ON_ORDER_ITEM into L_inbound;
      SQL_LIB.SET_MARK('CLOSE', 'C_ON_ORDER_ITEM', 'ORDHEAD, ORDLOC', 'item=' || I_item || ',loc=' || I_loc || ',date=' || to_char(I_eow_date,'YYYYMMDD'));
      close C_ON_ORDER_ITEM;

      SQL_LIB.SET_MARK('OPEN', 'C_GET_ALLOC_IN_ITEM', 'ALLOC_DETAIL, ALLOC_HEADER', 'item=' || I_item || ',loc=' || I_loc || ',date=NULL');
      open C_GET_ALLOC_IN_ITEM(I_item, I_loc, NULL);
      SQL_LIB.SET_MARK('FETCH', 'C_GET_ALLOC_IN_ITEM', 'ALLOC_DETAIL, ALLOC_HEADER', 'item=' || I_item || ',loc=' || I_loc || ',date=NULL');
      fetch C_GET_ALLOC_IN_ITEM into O_all_inbound;
      SQL_LIB.SET_MARK('CLOSE', 'C_GET_ALLOC_IN_ITEM', 'ALLOC_DETAIL, ALLOC_HEADER', 'item=' || I_item || ',loc=' || I_loc || ',date=NULL');
      close C_GET_ALLOC_IN_ITEM;

      O_all_inbound := O_all_inbound + L_inbound;

   end if;

   return TRUE;

EXCEPTION
   when OTHERS then
      O_error_message := SQL_LIB.CREATE_MSG('PACKAGE_ERROR',
                                            SQLERRM,
                                            L_program,
                                            to_char(SQLCODE));
      return FALSE;

END GET_SOH;
--------------------------------------------------------------------------------
-- CREATE_ORDER
--------------------------------------------------------------------------------
FUNCTION CREATE_ORDER(O_status_code       IN OUT VARCHAR2,
                      O_error_message     IN OUT VARCHAR2,
                      I_elc_ind           IN VARCHAR2)
RETURN BOOLEAN IS

   L_program       VARCHAR2(64)   := 'WD_ORDER_MODEL_SQL.CREATE_ORDER';

--   At this point we only care about the Item Parent MOQ, since the Transaction-level item MOQ was already
-- accounted for in the rounding process that happened in wd_order_model.pc
--   We have to join to wd_contract twice - once for Transaction-level item contracts and once for Item
-- Parent level contracts. Note that an item can have a contract at either the transaction level or the
-- parent level, but not both.
--   The "order by" is set up so that non-contract records are processed first.
--   All the records in the temporary table wd_gtt_order_wksht will have the same supplier/auto_po/loc/total_lead_time/dept,
-- since the pro C program wd_ordmod_pocre will group the records and populate the table that way.

   CURSOR C_get_order IS
      SELECT orders.item_parent,
             LAG(orders.item_parent, 1, 'xxx') OVER (ORDER BY orders.moq_grouping) prev_parent,
             orders.item,
             orders.wh,
             orders.source_wh,
             LEAD(orders.source_wh, 1, -1) OVER (ORDER BY orders.moq_grouping, orders.item_parent, orders.wh, orders.source_wh) next_source_wh,
             orders.loc_type,
             orders.stock_category,
             orders.chain,
             orders.needs_rounded,
             orders.needs_bundled,
             orders.parent_needs_bundled,
             orders.parent_needs_bundled_by_item,
             orders.dept,
             orders.primary_repl_supplier,
             orders.repl_country_id,
             orders.auto_po,
             orders.lead_time_weeks,
             orders.lead_time,
             orders.pickup_lead_time,
             orders.lead_time_adjustment,
             orders.order_model_head_rowid,
             orders.fill_rate_rowid,
             orders.parent_moq,
             orders.moq_grouping,
             LEAD(orders.moq_grouping, 1, -1) OVER (ORDER BY orders.moq_grouping) next_moq_grouping,
             orders.item_contract_moq,
             orders.item_length_of_contract,
             orders.item_earliest_order,
             orders.item_latest_order,
             orders.item_qty_ordered,
             orders.parent_contract_moq,
             orders.parent_length_of_contract,
             orders.parent_earliest_order,
             orders.parent_latest_order,
             orders.parent_qty_ordered,
             orders.orderable_ind,
             fr.review_cycle,
             fr.fill_rate_update_code
   FROM (SELECT owk.item_parent,
                owk.item,
                owk.wh,
                wfr.source_wh,
                decode(wfr.stock_category, 'W', 'W', 'S') loc_type,
                wfr.stock_category,
                owk.chain,
                iem.orderable_ind,
                owk.needs_rounded,
                NVL(owk.needs_bundled, owk.needs_rounded) needs_bundled,
                pnb.parent_needs_bundled,
                pnbi.parent_needs_bundled_by_item,
                owk.dept,
                owk.primary_repl_supplier,
                owk.repl_country_id,
                owk.auto_po,
                owk.lead_time_weeks,
                owk.lead_time,
                owk.pickup_lead_time,
                NVL(wha.lead_time_adjustment, 0) lead_time_adjustment,
                owk.order_model_head_rowid,
                owk.fill_rate_rowid,
                moq.moq parent_moq,
                CASE WHEN moq.moq IS     NULL AND prtcnt.contract_moq IS     NULL AND itmcnt.contract_moq IS     NULL
                        THEN 1
                     WHEN moq.moq IS NOT NULL AND prtcnt.contract_moq IS     NULL AND itmcnt.contract_moq IS     NULL
                        THEN 2
                     WHEN moq.moq IS     NULL AND prtcnt.contract_moq IS     NULL AND itmcnt.contract_moq IS NOT NULL
                        THEN 3
                     WHEN moq.moq IS     NULL AND prtcnt.contract_moq IS NOT NULL AND itmcnt.contract_moq IS     NULL
                        THEN 4
                     WHEN moq.moq IS NOT NULL AND prtcnt.contract_moq IS NOT NULL AND itmcnt.contract_moq IS     NULL
                        THEN 5
                     WHEN moq.moq IS NOT NULL AND prtcnt.contract_moq IS     NULL AND itmcnt.contract_moq IS NOT NULL -- should not be possible
                        THEN 6
                     WHEN moq.moq IS NOT NULL AND prtcnt.contract_moq IS NOT NULL AND itmcnt.contract_moq IS NOT NULL -- should not be possible
                        THEN 7
                     WHEN moq.moq IS     NULL AND prtcnt.contract_moq IS NOT NULL AND itmcnt.contract_moq IS NOT NULL -- should not be possible
                        THEN 8
                     END moq_grouping,
                itmcnt.contract_moq item_contract_moq,
                itmcnt.length_of_contract item_length_of_contract,
                itmcnt.earliest_order item_earliest_order,
                itmcnt.latest_order item_latest_order,
                itmcnt.qty_ordered item_qty_ordered,
                prtcnt.contract_moq parent_contract_moq,
                prtcnt.length_of_contract parent_length_of_contract,
                prtcnt.earliest_order parent_earliest_order,
                prtcnt.latest_order parent_latest_order,
                prtcnt.qty_ordered parent_qty_ordered
           FROM wd_gtt_order_wksht owk
           JOIN wd_fill_rate wfr
             ON (owk.fill_rate_rowid = wfr.rowid)
           JOIN item_master iem ON (owk.item = iem.item)
      LEFT JOIN (SELECT ipb.item_parent,
                        ipb.loc,
                        SUM(ipb.needs_bundled) parent_needs_bundled
                   FROM wd_item_parent_bundle ipb
                   JOIN wd_gtt_order_wksht wks ON (ipb.item = wks.item AND ipb.item_parent = wks.item_parent AND ipb.loc = wks.wh)
                  WHERE ipb.week_no = 1
               GROUP BY ipb.item_parent, ipb.loc) pnb
             ON (owk.item_parent = pnb.item_parent AND owk.wh = pnb.loc)
      LEFT JOIN (SELECT ipb.item,
                        ipb.loc,
                        ipb.needs_bundled parent_needs_bundled_by_item
                   FROM wd_item_parent_bundle ipb
                   JOIN wd_gtt_order_wksht wks ON (ipb.item = wks.item AND ipb.item_parent = wks.item_parent AND ipb.loc = wks.wh)
                  WHERE ipb.week_no = 1) pnbi
             ON (owk.item = pnbi.item AND owk.wh = pnbi.loc)
      LEFT JOIN wd_moq moq
             ON (owk.item_parent = moq.item AND owk.chain = moq.chain)
      LEFT JOIN (SELECT DISTINCT c.item,
                        c.chain,
                        c.contract_moq,
                        c.length_of_contract,
                        cr.earliest_order,
                        cr.latest_order,
                        cr.qty_ordered
                   FROM wd_contract c
                   JOIN wd_gtt_order_wksht wks ON (c.item = wks.item AND c.chain = wks.chain)
              LEFT JOIN (SELECT wcr.item,
                                wcr.chain,
                                MIN(wcr.order_date) earliest_order,
                                MAX(wcr.order_date) latest_order,
                                SUM(wcr.order_qty) qty_ordered
                           FROM wd_contract_results wcr
                           JOIN wd_gtt_order_wksht wks ON (wcr.item = wks.item AND wcr.chain = wks.chain)
                       GROUP BY wcr.item, wcr.chain) cr ON (cr.item = c.item AND cr.chain = c.chain)) itmcnt
             ON (owk.item = itmcnt.item AND owk.chain = itmcnt.chain)
      LEFT JOIN (SELECT DISTINCT c.item,
                        c.chain,
                        c.contract_moq,
                        c.length_of_contract,
                        cr.earliest_order,
                        cr.latest_order,
                        cr.qty_ordered
                   FROM wd_contract c
                   JOIN wd_gtt_order_wksht wks ON (c.item = wks.item_parent AND c.chain = wks.chain)
              LEFT JOIN (SELECT wcr.item,
                                wcr.chain,
                                MIN(wcr.order_date) earliest_order,
                                MAX(wcr.order_date) latest_order,
                                SUM(wcr.order_qty) qty_ordered
                           FROM wd_contract_results wcr
                           JOIN wd_gtt_order_wksht wks ON (wcr.item = wks.item_parent AND wcr.chain = wks.chain)
                       GROUP BY wcr.item, wcr.chain) cr
                     ON (c.item = cr.item AND c.chain = cr.chain) ) prtcnt
             ON (owk.item_parent = prtcnt.item AND owk.chain = prtcnt.chain)
           JOIN (SELECT wh.wh,
                        wha.lead_time_adjustment                                 --
                   FROM wh                                                       -- Get the lead time adjustment
                   JOIN wd_wh_attributes wha ON (wh.physical_wh = wha.wh)        -- from the physical wh related
                   UNION ALL                                                     -- to the vwh or store.
                 SELECT store,                                                   --
                        lead_time_adjustment                                     --
                   FROM store_hierarchy
                   JOIN (SELECT org_hier_value chain,
                                lead_time_adjustment
                           FROM wh
                           JOIN wd_wh_attributes wha ON (wh.physical_wh = wha.wh)
                          WHERE wh.wh = wh.physical_wh) USING (chain)
                   ) wha
             ON (owk.wh = wha.wh)
   ) orders
JOIN wd_order_model_head omh ON (orders.order_model_head_rowid = omh.rowid)
JOIN wd_fill_rate fr ON (orders.fill_rate_rowid = fr.rowid)
WHERE omh.order_no IS NULL
   ORDER BY orders.moq_grouping, orders.item_parent, orders.wh, orders.source_wh, orders.needs_bundled desc
FOR UPDATE OF omh.rejection_reason, omh.order_no, fr.last_review_date NOWAIT;


   CURSOR C_num_shared_locs(CI_share_type  VARCHAR2) IS
      SELECT COUNT(DISTINCT loc)
        FROM wd_gtt_sharing
       WHERE (CI_share_type = 'TRAN_CNT' AND tran_cnt = 'Y')
          OR (CI_share_type = 'PRNT_CNT' AND prnt_cnt = 'Y')
          OR (CI_share_type = 'PRNT_MOQ' AND prnt_moq = 'Y');

-- Get the total needs of the Transaction-level item over the period limited by the contract
-- Future orders created by a previous run of Order Model will be accounted for in
-- wd_ordermodel.pc, and those expected receipts will be subtracted from the needs within
-- that process.
   CURSOR C_transaction_needs (CI_item            wd_item_bundle.item%TYPE,
                               CI_wh              wd_item_bundle.loc%TYPE,
                               CI_contract_limit  period.vdate%TYPE) IS
      SELECT SUM(needs_bundled)
        FROM wd_item_bundle
       WHERE item = CI_item
         AND loc = CI_wh
         AND eow_date < CI_contract_limit;

-- Get the total needs of the Transaction-level item over the period limited by the contract
-- at all warehouses, for shared transaction contract
   CURSOR C_tran_needs_all_wh (CI_item            wd_item_bundle.item%TYPE,
                               CI_contract_limit  period.vdate%TYPE) IS
      SELECT SUM(needs_bundled)
        FROM wd_item_bundle a
       WHERE item = CI_item
         AND eow_date < CI_contract_limit;

   CURSOR C_parent_needs_week_one(CI_share_type  VARCHAR2) IS
      SELECT SUM(needs_bundled)
        FROM wd_item_parent_bundle
       WHERE week_no = 1
         AND (item, loc) IN (SELECT item, loc
                               FROM wd_gtt_sharing
                              WHERE (CI_share_type = 'PRNT_CNT' AND prnt_cnt = 'Y')
                                 OR (CI_share_type = 'PRNT_MOQ' AND prnt_moq = 'Y')
                               );

-- Get the total needs of the parent-level item over the period limited by the contract
-- Future orders created by a previous run of Order Model will be accounted for in
-- wd_ordermodel.pc, and those expected receipts will be subtracted from the needs within
-- that process.
   CURSOR C_parent_needs (CI_item_parent      wd_item_parent_bundle.item%TYPE,
                          CI_wh               wd_item_parent_bundle.loc%TYPE,
                          CI_contract_limit   period.vdate%TYPE) IS
      SELECT SUM(needs_bundled)
        FROM wd_item_parent_bundle
       WHERE item_parent = CI_item_parent
         AND eow_date < CI_contract_limit
         AND (   (CI_wh IS     NULL AND (item, loc) IN (SELECT item, loc FROM wd_gtt_sharing WHERE prnt_cnt = 'Y'))
              OR (CI_wh IS NOT NULL AND loc = CI_wh));

-- Get the total needs of the parent-level item over the period limited by the contract
-- Future orders created by a previous run of Order Model will be accounted for in
-- wd_ordermodel.pc, and those expected receipts will be subtracted from the needs within
-- that process. This cursor also takes the parent MOQ into account, and makes sure only
-- rolled up bundled quantities that meet the MOQ are included.
   CURSOR C_parent_needs_prnt_moq (CI_item_parent      wd_item_parent_bundle.item%TYPE,
                                     CI_wh               wd_item_parent_bundle.loc%TYPE,
                                     CI_contract_limit   period.vdate%TYPE,
                                     CI_parent_MOQ       wd_moq.moq%TYPE,
                                     CI_prnt_cnt         VARCHAR2,
                                     CI_prnt_moq         VARCHAR2,
                                     CI_enforce_moq      VARCHAR2) IS
      SELECT NVL(SUM(needs_by_date), 0)
        FROM (SELECT DISTINCT week_no, dummy, needs_by_date FROM (
              SELECT week_no,
                     DECODE(CI_prnt_moq, 'SHARED', week_no, loc) dummy,
                     SUM(needs_bundled) OVER (PARTITION BY week_no, DECODE(CI_prnt_moq, 'SHARED', week_no, loc)) needs_by_date
                FROM wd_item_parent_bundle ipb
               WHERE ipb.item_parent = CI_item_parent
                 AND ipb.eow_date < CI_contract_limit
                 AND (ipb.item, ipb.loc) IN (SELECT item, loc
                                               FROM wd_gtt_sharing
                                              WHERE prnt_cnt = 'Y')
                 AND EXISTS (SELECT 1
                               FROM wd_item_parent_bundle b
                              WHERE b.item_parent = ipb.item_parent
                                AND b.loc = DECODE(CI_prnt_cnt, 'SHARED', b.loc, ipb.loc)
                                AND b.week_no = 1
                                AND b.needs_bundled > 0)
              ))
               WHERE (CI_enforce_moq = 'NO'  AND ((week_no = 1 and needs_by_date >= CI_parent_MOQ) or (week_no > 1)))
                  or (CI_enforce_moq = 'YES' AND ((                needs_by_date >= CI_parent_MOQ)                 ));


-- get the number of future orders created for a given item at a given location
   CURSOR C_future_order_count (CI_item      wd_gtt_future_orders.item%TYPE,
                                CI_loc       wd_gtt_future_orders.loc%TYPE) IS
      SELECT COUNT(*)
        FROM wd_gtt_future_orders
       WHERE item = CI_item
         AND loc = CI_loc;

-- Get the list of dates on which future orders will be created
-- Future orders created by a previous run of Order Model will be accounted for in
-- wd_ordermodel.pc, and those expected receipts will be subtracted from the needs within
-- that process.
   CURSOR C_future_order_dates IS
      SELECT eow_date,
             loc,
             source_wh,
             SUM(needs_bundled) ordered_needs
        FROM wd_gtt_future_orders
    GROUP BY eow_date, loc, source_wh;

-- get the future orders created for contracts by date
   CURSOR C_future_order_items (CI_date  DATE, CI_loc wd_gtt_future_orders.loc%TYPE, CI_source_wh wd_gtt_future_orders.source_wh%TYPE) IS
      SELECT item,
             loc,
             repl_country_id,
             needs_bundled,
             order_model_head_rowid
        FROM wd_gtt_future_orders
       WHERE eow_date = CI_date
         AND loc = CI_loc
         AND NVL(source_wh, -1) = NVL(CI_source_wh, -1);
   TYPE LT_future_order_items_TBL IS TABLE OF C_future_order_items%ROWTYPE;
   CL_future_order_items   LT_future_order_items_TBL;

-- Get supplier-level attributes.
   CURSOR C_supplier (CI_supplier      sups.supplier%TYPE) IS
      SELECT a.currency_code,
             a.terms,
             a.edi_po_ind,
             a.pre_mark_ind,
             NVL(b.fob_ship_days, 7),           -- default to 1 week before cancel date
             NVL(b.fob_cancel_day_week, 6),     -- default to Friday
             sup_status
        FROM sups a
   LEFT JOIN wd_sup_attributes b ON (a.supplier = b.supplier)
       WHERE a.supplier = CI_supplier;

-- Set the last review date to the previous Monday (or today, if today is Monday)
-- Sunday gets set to last Monday, not next Monday
   CURSOR C_get_last_review_date IS
      SELECT CASE WHEN TO_NUMBER(TO_CHAR(vdate,'D')) > 1 THEN vdate - (TO_NUMBER(TO_CHAR(vdate,'D')) - 2)
                  ELSE                                        vdate - 6
             END review_date
        FROM period;

   CURSOR C_enforce_parent_moq_group_5 is
      SELECT DECODE(uda_value, enforce_parent_moq_uda_yes_val, 'YES', 'NO') enforce_moq
        FROM uda_item_lov
  CROSS JOIN wd_system_options
  CROSS JOIN (SELECT item LX_item FROM wd_gtt_order_wksht WHERE ROWNUM = 1)
       WHERE uda_id = enforce_parent_moq_uda_id
        AND item = LX_item;


   L_table                 VARCHAR2(50);
   L_first_time            BOOLEAN;
   L_vdate                 period.vdate%TYPE;
   L_eow_vdate             period.vdate%TYPE;
   L_last_review_date      period.vdate%TYPE;
   L_orderdtl_REC     WD_ORDERDTL_REC    := NULL;
   L_orderdtl_TBL     WD_ORDERDTL_TBL    := WD_ORDERDTL_TBL();

   TYPE LT_rowid_TBL IS TABLE OF ROWID;
   LT_order_rowid          LT_rowid_TBL         := LT_rowid_TBL();
   LT_fillrate_rowid       LT_rowid_TBL         := LT_rowid_TBL();

   L_rejection_reason      wd_order_model_head.rejection_reason%TYPE := NULL;
   L_total_needs           wd_item_bundle.needs_bundled%TYPE;
   L_parent_needs_all_loc  wd_item_bundle.needs_bundled%TYPE;
   L_all_week_one_needs    wd_item_bundle.needs_bundled%TYPE;
   L_contract_moq          wd_contract.contract_moq%TYPE;         -- total contract MOQ (may be parent or transaction; item cannot have both)
                                                                  -- used to determine when enough future orders have been created, since contract has been met
   L_last_order_parent     wd_order_model_head.item%TYPE := '-1'; -- If an order is created for an item with a parent because of a Parent MOQ or Parent Contract
                                                                  -- all children of the parent must also be ordered. This variable stores the Item Parent.

   L_dummy                 NUMBER;
   L_order_no              ordhead.order_no%TYPE;
   L_future_rows           NUMBER;
   L_future_row_count      NUMBER;

   L_shared_tran_cnt_moq   VARCHAR2(6);
   L_shared_prnt_moq       VARCHAR2(6);
   L_shared_prnt_cnt_moq   VARCHAR2(6);
   L_other_location_moq    VARCHAR2(6);
   L_num_shared            NUMBER;

   L_primary_repl_supplier wd_gtt_order_wksht.primary_repl_supplier%TYPE;
   L_lead_time             wd_gtt_order_wksht.lead_time%TYPE;
   L_pickup_lead_time      wd_gtt_order_wksht.pickup_lead_time%TYPE;
   L_lead_time_adjustment  wd_wh_attributes.lead_time_adjustment%TYPE;
   L_dept                  wd_gtt_order_wksht.dept%TYPE;
   L_wh                    wd_gtt_order_wksht.wh%TYPE;
   L_chain                 wd_gtt_order_wksht.chain%TYPE;
   L_status                wd_gtt_order_wksht.auto_po%TYPE;
   L_loc_type              wd_order_model_head.loc_type%TYPE;
   L_source_wh             wd_fill_rate.source_wh%TYPE;
   L_stock_category        wd_fill_rate.stock_category%TYPE;

   L_currency_code         sups.currency_code%TYPE;
   L_terms                 sups.terms%TYPE;
   L_edi_po_ind            sups.edi_po_ind%TYPE;
   L_pre_mark_ind          sups.pre_mark_ind%TYPE;
   L_fob_ship_days         wd_sup_attributes.fob_ship_days%TYPE;
   L_fob_cancel_day_week   wd_sup_attributes.fob_cancel_day_week%TYPE;
   L_sup_status            sups.sup_status%TYPE;
   L_enforce_moq           VARCHAR2(3);

   L_nohint                BINARY_INTEGER DEFAULT DBMS_APPLICATION_INFO.SET_SESSION_LONGOPS_NOHINT;
   L_rindex                BINARY_INTEGER DEFAULT L_nohint;
   L_slno                  BINARY_INTEGER;
   L_counter               NUMBER := 0;
   L_total_work            NUMBER := 0;

-- This function is accessible only from within the CREATE_ORDER function.
-- It builds the order header PL/SQL structure and uses the details structure
-- from CREATE_ORDER in the call.
-- Bill C 03/28/18  -extensive modifications
-- RIB is no longer used to create order, PO induction via ODS file will
-- be used instead
--
FUNCTION MAKE_ORDER(O_status_code             IN OUT VARCHAR2,
                       O_error_message           IN OUT VARCHAR2,
                       O_order_no                IN OUT ordhead.order_no%TYPE,
                       I_primary_repl_supplier   IN     sups.supplier%TYPE,
                       I_start_date              IN     DATE,
                       I_lead_time               IN     item_supp_country.lead_time%TYPE,
                       I_pickup_lead_time        IN     item_supp_country.lead_time%TYPE,
                       I_lead_time_adjustment    IN     wd_wh_attributes.lead_time_adjustment%TYPE,
                       I_dept                    IN     deps.dept%TYPE,
                       I_status                  IN     wd_gtt_order_wksht.auto_po%TYPE,
                       I_currency_code           IN     sups.currency_code%TYPE,
                       I_terms                   IN     sups.terms%TYPE,
                       I_edi_po_ind              IN     sups.edi_po_ind%TYPE,
                       I_pre_mark_ind            IN     sups.pre_mark_ind%TYPE,
                       I_fob_ship_days           IN     wd_sup_attributes.fob_ship_days%TYPE,
                       I_fob_cancel_day_week     IN     wd_sup_attributes.fob_cancel_day_week%TYPE,
                       I_loc_type                IN     wd_order_model_head.loc_type%TYPE,
                       I_source_wh               IN     wd_fill_rate.source_wh%TYPE,
                       I_orderdtl_TBL            IN OUT WD_ORDERDTL_TBL)
   RETURN BOOLEAN IS

      L_program       VARCHAR2(64)   := 'WD_ORDER_MODEL_SQL.MAKE_ORDER';

      L_orderdesc_REC         WD_ORDERDESC_REC   := NULL;
      L_message_type          VARCHAR2(255)        := 'ordercre';
      L_rib_oid               NUMBER               := 0; -- RIB object ID

      L_purchase_type         SUP_INV_MGMT.PURCHASE_TYPE%TYPE;
      L_pickup_loc            ordhead.pickup_loc%TYPE;
      L_in_whse_date          DATE;
      L_cancel_date           DATE;
      L_ship_date             DATE;
      L_orig_loc              WD_FILL_RATE.LOC%TYPE;
      L_cancel_days_offset    NUMBER;
      L_first_through_wo      BOOLEAN;
      L_wo_id                 wo_head.wo_id%TYPE;
      L_seqno                 NUMBER;
      L_buyer                 deps.buyer%TYPE;
      L_physical_wh           wh.wh%TYPE;
      L_discharge_port        ordhead.discharge_port%TYPE;

      L_import_order_ind      ordhead.import_order_ind%TYPE;  --Added to address Defect #1146  LK - 01/14/2019
      L_dis_port              ordhead.discharge_port%TYPE;    --Added to address Defect #1146  LK - 01/21/2019

-- Get the Physical Warehouse
      CURSOR C_physical_wh (CI_vwh   WH.WH%TYPE) is
         SELECT physical_wh
           FROM wh
          WHERE wh = CI_vwh;

   BEGIN
dbms_output.put_line('within Making order #');

      L_in_whse_date := I_start_date + I_lead_time + I_pickup_lead_time + I_lead_time_adjustment;

      L_cancel_days_offset := MOD(TO_CHAR(I_start_date + I_lead_time + I_lead_time_adjustment, 'D') - I_fob_cancel_day_week, 7);
      IF L_cancel_days_offset < 0 THEN
         L_cancel_days_offset := L_cancel_days_offset + 7;
      END IF;

	  /* v1.01 started
      IF I_orderdtl_TBL(1).origin_country_id = 'US' THEN
         L_ship_date := I_start_date + I_lead_time + I_lead_time_adjustment;
         L_cancel_date := L_ship_date + I_fob_ship_days;
         L_in_whse_date := L_in_whse_date + I_fob_ship_days;
      ELSE
         L_cancel_date := (I_start_date + I_lead_time + I_lead_time_adjustment) - L_cancel_days_offset;
         L_ship_date := L_cancel_date - I_fob_ship_days;
      END IF;
	  v1.01 - ended  */

	  /* v1.01 started */
	   L_ship_date := I_start_date + I_lead_time + I_lead_time_adjustment;
       L_cancel_date := L_ship_date + I_fob_ship_days;
       L_in_whse_date := L_in_whse_date + I_fob_ship_days;
	  /* v1.01 - ended  */


-- Get the next order nuber from the order number sequence,
-- and make sure the number is not currently in use.
      if NOT GET_ORDER_NUMBER(O_error_message,
                              I_primary_repl_supplier,
                              O_order_no) then
         return FALSE;
      end if;
dbms_output.put_line('RMS fetched PO number '||O_order_no);

dbms_output.put_line('in_whse_date (NAD)=' || L_in_whse_date || ', start_date=' || I_start_date || ', lead_time=' || I_lead_time || ', pickup_lead_time=' || I_pickup_lead_time || ', lead_time_adjustment=' || I_lead_time_adjustment || ', VDATE=' || L_vdate);
dbms_output.put_line('Cancel Date (LSD)=' || L_cancel_date || ', Ship Date (ESD)=' || L_ship_date || ', L_cancel_days_offset=' || L_cancel_days_offset);

      if I_source_wh is not NULL then
         L_orig_loc := I_orderdtl_TBL(I_orderdtl_TBL.FIRST).location;
         for i in I_orderdtl_TBL.FIRST..I_orderdtl_TBL.LAST loop
            I_orderdtl_TBL(i).location := I_source_wh;
            I_orderdtl_TBL(i).location_type := 'W';
         end loop;
      elsif I_loc_type = 'S' then
         for i in I_orderdtl_TBL.FIRST..I_orderdtl_TBL.LAST loop
            I_orderdtl_TBL(i).location_type := 'S';
         end loop;
      end if;

      L_orderdesc_REC :=
            WD_orderdesc_REC(  O_order_no,              -- REQ order_no
                               I_primary_repl_supplier, -- REQ supplier
                               I_currency_code,         -- ... currency_code
                               I_terms,                 -- ... terms
                               L_in_whse_date,          -- ... not_before_date
                               L_in_whse_date,          -- ... not_after_date
                               NULL,                    -- ... otb_eow_date
                               I_dept,                  -- ... dept
                               'W',                     -- REQ status
                               NULL,                    -- ... exchange_rate
                               'Y',                     -- ... include_on_ord_ind
                               L_vdate,                 -- ... written_date
                               I_orderdtl_TBL,     -- ... XOrderDtl_TBL
                               '2',                     -- ... orig_ind (0 means system generated, but XORDER only accepts 2,6,7,8)
                               I_edi_po_ind,            -- ... edi_po_ind
                               I_pre_mark_ind,          -- ... pre_mark_ind
                               'ORDER_MODEL',           -- ... user_id
                               NULL);                   -- ... comment_desc

dbms_output.put_line('L_orderdesc_REC :='||O_order_no);

----
--DEFECT #1146 - import_order_ind was not being populated resulting in the wrong discharge_port appearing on the PO  LK - 01/14/2019
----

      SELECT import_order_ind, discharge_port into L_import_order_ind, L_dis_port
        FROM (SELECT DECODE(discharge_port, 'DOMDP', 'N', 'Y') as import_order_ind, discharge_port    --Added to address Defect #1146  LK - 01/14/2019
                FROM sup_import_attr
               WHERE supplier = I_primary_repl_supplier)
       WHERE ROWNUM = 1;

       dbms_output.put_line('Passes import attribute select');

/*
      SELECT oh_dpv.import_order_ind, oh_dpv.discharge_port INTO L_import_order_ind, L_dis_port  --Added to address Defect #1146. Changed logic to align with ordhead.  LK - 01/23/2019
        FROM ( SELECT NVL(oh_lsd.import_order_ind, oh_ls.import_order_ind) import_order_ind,
                      NVL(oh_lsd.discharge_port, oh_ls.discharge_port) discharge_port
                 FROM ( SELECT oh.import_order_ind, oh.discharge_port
                          FROM ordhead oh
                         WHERE oh.location = L_orig_loc
                           AND oh.supplier = I_primary_repl_supplier
                           AND oh.dept = I_dept ) oh_lsd,      --ordhead location,supplier, department (oh_lsd)
                      ( SELECT oh.import_order_ind, oh.discharge_port
                          FROM ordhead oh
                         WHERE oh.location = L_orig_loc
                           AND oh.supplier = I_primary_repl_supplier ) oh_ls    --ordhead location, supplier (oh_ls)
               WHERE ROWNUM = 1 ) oh_dpv;
*/


      insert into WD_ROAR_ORDHEAD (order_no,
                                   supplier,
                                   currency_code,
                                   terms,
                                   not_before_date,
                                   not_after_date,
                                   otb_eow_date,
                                   dept,
                                   status,
                                   exchange_rate,
                                   include_on_order_ind,
                                   written_date,
                                   orig_ind,
                                   edi_po_ind,
                                   import_order_ind,    --Added to address Defect #1146  LK - 01/14/2019
                                   discharge_port,      --Added to address Defect #1146  LK - 01/14/2019
                                   pre_mark_ind,
                                   stock_category,
                                   last_upd_id,
                                   comment_desc)
                           VALUES(O_order_no,              -- REQ order_no
                                  I_primary_repl_supplier, -- REQ supplier
                                  I_currency_code,         -- ... currency_code
                                  I_terms,                 -- ... terms
                                  L_in_whse_date,          -- ... not_before_date
                                  L_in_whse_date,          -- ... not_after_date
                                  NULL,                    -- ... otb_eow_date
                                  I_dept,                  -- ... dept
                                  I_status,                -- REQ status
                                  NULL,                    -- ... exchange_rate
                                  'Y',                     -- ... include_on_ord_ind
                                  L_vdate,                 -- ... written_date
                                  --I_orderdtl_TBL,     -- ... XOrderDtl_TBL
                                 -- I_orderdtl_TBL,     -- ... XOrderDtl_TBL
                                  '2',                     -- ... orig_ind
                                  I_edi_po_ind,            -- ... edi_po_ind
                                  L_import_order_ind,      -- ... import_order_ind  --Added to address Defect #1146  LK - 01/14/2019
                                  L_dis_port,              -- ... discharge_port    --Added to address Defect #1146  LK - 01/14/2019
                                  I_pre_mark_ind,          -- ... pre_mark_ind
                                  CASE WHEN I_loc_type = 'W' THEN 'W' ELSE NVL2(I_source_wh, 'X', 'D') END,    -- stock category is W for warehouses, X for store delivery cross-docked through source_wh, else D for DSD
                                  'ORDER_MODEL',           -- ... user_id
                                  NULL);                   -- ... comment_desc
---
--- insert wd_roar_orddetail

      for i in I_orderdtl_TBL.FIRST..I_orderdtl_TBL.LAST loop
          insert into WD_ROAR_ORDDETAIL (order_no,
                             item,
                             location,
                             loc_type,
                             ref_item,
                             unit_cost,
                             origin_country_id,
                             processing_type,
                             processing_wh,
                             supp_pack_size,
                             qty_ordered,
                             cancel_code)              --future?
                     VALUES(O_order_no,
                            I_orderdtl_TBL(i).item,
                            I_orderdtl_TBL(i).location,
                            I_orderdtl_TBL(i).location_type,
                            I_orderdtl_TBL(i).ref_item,
                            I_orderdtl_TBL(i).unit_cost,
                            I_orderdtl_TBL(i).origin_country_id,
                            NULL,  --processing_type,
                            I_source_wh,  --processing_wh,
                            I_orderdtl_TBL(i).supp_pack_size,
                            I_orderdtl_TBL(i).qty_ordered,
                            NULL);                    -- ... cancel_ind
---
      end loop;

      SELECT buyer into L_buyer
        FROM ( SELECT NVL(sourcing_manager, d.buyer) as buyer
                 FROM wd_item_attributes, (select distinct im.item, d.buyer from item_master im, deps d where im.dept = d.dept) d
                WHERE wd_item_attributes.item IN ( SELECT item FROM wd_roar_orddetail WHERE order_no = O_order_no)
                AND d.item = wd_item_attributes.item
                GROUP BY sourcing_manager, d.buyer
                ORDER BY COUNT(sourcing_manager) DESC )
       WHERE ROWNUM = 1;


      SELECT dpv.discharge_port INTO L_discharge_port
        FROM (SELECT DECODE(ohv.import_order_ind, 'N', ohv.discharge_port, NVL(cdv.discharge_port_override, ohv.discharge_port)) discharge_port
                FROM code_head ch
                    ,(SELECT cd.code_type
                          ,SUBSTR(cd.code_desc, INSTR(cd.code_desc, '|', 1, 1) + 1) discharge_port_override
                        FROM code_detail cd
                       WHERE cd.code_type = 'PODP'
                         AND SUBSTR(cd.code_desc, 1, INSTR(cd.code_desc, '|', 1, 1) - 1) = TO_CHAR(I_orderdtl_TBL(1).location)) cdv
                    ,(SELECT oh.import_order_ind, oh.discharge_port FROM wd_roar_ordhead oh WHERE oh.order_no = O_order_no) ohv
               WHERE ch.code_type = 'PODP'
                 AND cdv.code_type (+) = ch.code_type
                 AND ROWNUM = 1) dpv;

dbms_output.put_line('Update wd_roar_ordhead');
      UPDATE wd_roar_ordhead
         SET earliest_ship_date = L_ship_date,
             latest_ship_date = L_cancel_date,
             pickup_date = L_ship_date,   -- using ship date for pickup date
             orig_ind = '2',           -- 0 means system generated (replenishment)
             location = I_orderdtl_TBL(1).location,
             loc_type = I_orderdtl_TBL(1).location_type,
             purchase_type = L_purchase_type,
             pickup_loc = L_pickup_loc,
             pre_mark_ind = NVL2(I_source_wh, 'Y', 'N'),
             discharge_port = L_discharge_port,
             buyer = L_buyer
             WHERE order_no = O_order_no;

      if I_source_wh is not NULL then
         for i in I_orderdtl_TBL.FIRST..I_orderdtl_TBL.LAST loop
            insert into wd_order_model_alc (item,
                                            from_loc,
                                            to_loc,
                                            order_no)
                                    values (I_orderdtl_TBL(i).item,
                                            I_orderdtl_TBL(i).location,
                                            L_orig_loc,
                                            O_order_no);
         end loop;
      end if;

--

dbms_output.put_line('end of make_order function');
      return TRUE;
   EXCEPTION
      when OTHERS then
         O_error_message := SQL_LIB.CREATE_MSG('PACKAGE_ERROR',
                                               SQLERRM,
                                               L_program,
                                               to_char(SQLCODE));
        dbms_output.put_line('make_order function exception occurred');
         return FALSE;
dbms_output.put_line('make_order function ok?');
   END MAKE_ORDER;

BEGIN

dbms_output.put_line('Create Order start');

   L_first_time := TRUE;
   L_vdate := GET_VDATE;
   L_eow_vdate := L_vdate + (7 - TO_NUMBER(TO_CHAR(L_vdate,'D')));
   LT_order_rowid.DELETE;     -- reset the list of orders
   LT_fillrate_rowid.DELETE;     -- reset the list of orders

   DELETE wd_gtt_future_orders;

   OPEN C_get_last_review_date;
   FETCH C_get_last_review_date into L_last_review_date;
   CLOSE C_get_last_review_date;

   OPEN C_enforce_parent_moq_group_5;
   FETCH C_enforce_parent_moq_group_5 into L_enforce_moq;
   CLOSE C_enforce_parent_moq_group_5;
   if L_enforce_moq IS NULL then
      L_enforce_moq := 'NO';
   end if;

   SELECT COUNT(*) INTO L_total_work FROM wd_gtt_order_wksht;

   L_table := 'wd_order_model_head, wd_fill_rate';
   dbms_output.put_line('just before loop');
   for C_rec in C_get_order loop
      dbms_output.put_line('start of loop');
      L_counter := L_counter + 1;
      dbms_application_info.set_session_longops(  rindex =>  L_rindex,  slno   =>  L_slno, op_name => 'wd_ordmod_pocre',  target  =>  0,  target_desc => 'WD_ORDER_MODEL_HEAD',
                 context     => 0,  sofar       => L_counter,  totalwork   => L_total_work, units       => 'Records' );

      L_rejection_reason := NULL;
      L_future_rows := 0;
      L_chain := C_rec.chain;
      L_source_wh := C_rec.source_wh;


-- These values won't change until the next call to the function, since this function will be called
-- once for each logical unit of work in wd_ordmod_pocre.pc.  We snapshot them here because we need
-- the values outside the loop to create the orders in the wd_gtt_future_orders table.
      if L_first_time then

         L_primary_repl_supplier := C_rec.primary_repl_supplier;
         L_lead_time := C_rec.lead_time;
         L_pickup_lead_time := C_rec.pickup_lead_time;
         L_lead_time_adjustment := C_rec.lead_time_adjustment;
         L_dept := C_rec.dept;
         L_wh := C_rec.wh;
         L_status := C_rec.auto_po;
         L_loc_type := C_rec.loc_type;
         L_stock_category := C_rec.stock_category;

-- Get the supplier-level attributes
dbms_output.put_line('fetch supplier');
         open C_supplier(L_primary_repl_supplier);
         fetch C_supplier into L_currency_code,
                               L_terms,
                               L_edi_po_ind,
                               L_pre_mark_ind,
                               L_fob_ship_days,
                               L_fob_cancel_day_week,
                               L_sup_status;
         close C_supplier;

         L_first_time := FALSE;

      end if;

      DELETE wd_gtt_sharing;

-- Is the transaction item contract shared? (grouping #3)
-- If "yes", set wd_gtt_sharing.tran_cnt = Y for the item/locs
-- that are sharing the transaction item contract.
      if C_rec.moq_grouping = 3 then
dbms_output.put_line('Merging to get number of shared locations');
         MERGE INTO wd_gtt_sharing dest
          USING (WITH fr AS (SELECT a.item, a.loc, a.chain, a.primary_repl_supplier, a.repl_country_id, a.auto_po, a.review_cycle
                               FROM wd_fill_rate a
                               JOIN wd_gtt_order_wksht wks ON (a.item = wks.item)                   -- this is a one-to-many relationship
                               JOIN item_supp_country b ON (a.item = b.item AND a.primary_repl_supplier = b.supplier AND a.repl_country_id = b.origin_country_id)
                         CROSS JOIN period
                              WHERE deactivate_date IS NULL
                                AND sku_projection_ind = 'Y'
                                AND a.auto_po != 'N'
                                ),
                      isc AS (SELECT item, supplier, origin_country_id, NVL(lead_time,0) lead_time
                                FROM item_supp_country)
                (SELECT DISTINCT a.item, fr.loc
                   FROM wd_contract a
                   JOIN fr ON (a.item = fr.item AND a.chain = fr.chain)
                   JOIN isc ON (fr.item = isc.item AND fr.primary_repl_supplier = isc.supplier AND fr.repl_country_id = isc.origin_country_id)
                  WHERE fr.item = C_rec.item
                    AND (fr.item, a.contract_moq, a.length_of_contract, fr.review_cycle, isc.lead_time, fr.auto_po, isc.supplier) IN
                        (SELECT a.item, a.contract_moq, a.length_of_contract, fr.review_cycle, isc.lead_time, fr.auto_po, isc.supplier
                           FROM wd_contract a
                           JOIN fr ON (a.item = fr.item AND a.chain = fr.chain)
                           JOIN isc ON (fr.item = isc.item AND fr.primary_repl_supplier = isc.supplier AND fr.repl_country_id = isc.origin_country_id)
                          WHERE fr.item = C_rec.item
                            AND fr.loc = C_rec.wh) ) ) src
             ON (src.item = dest.item AND src.loc = dest.loc)
       WHEN MATCHED
           THEN UPDATE SET tran_cnt = 'Y'
       WHEN NOT MATCHED
           THEN INSERT (item,
                        loc,
                        tran_cnt)
                VALUES (src.item,
                        src.loc,
                        'Y');
dbms_output.put_line(SQL%ROWCOUNT || ' rows merged');

         OPEN C_num_shared_locs('TRAN_CNT');
         FETCH C_num_shared_locs INTO L_num_shared;
         CLOSE C_num_shared_locs;
         if L_num_shared > 1 then
            L_shared_tran_cnt_moq := 'SHARED';
         else
            L_shared_tran_cnt_moq := 'NOT';
         end if;
dbms_output.put_line('item ' || C_rec.item || ' is shared with ' || to_char(L_num_shared) || ' other locations (' || L_shared_tran_cnt_moq || ')');

         SELECT SUM(omh.needs_bundled) INTO L_all_week_one_needs
           FROM wd_order_model_head omh
           JOIN wd_gtt_order_wksht wks ON (omh.item = wks.item)
      LEFT JOIN (SELECT * FROM wd_gtt_sharing WHERE tran_cnt = 'Y') ws ON (omh.item = ws.item and omh.loc = ws.loc)
          WHERE omh.item = C_rec.item
       GROUP BY omh.item;
dbms_output.put_line('L_all_week_one_needs = ' || L_all_week_one_needs);
      end if;

-- Is the parent contract shared? (groupings #4, #5)
-- If "yes", set wd_gtt_sharing.prnt_cnt = Y for the item/locs
-- that are sharing the parent contract.
      if C_rec.moq_grouping in (4, 5) then
         MERGE INTO wd_gtt_sharing dest
          USING (WITH fr AS (SELECT a.item, a.loc, a.chain, a.primary_repl_supplier, a.repl_country_id, a.auto_po, a.review_cycle
                               FROM wd_fill_rate a
                               JOIN item_supp_country b ON (a.item = b.item AND a.primary_repl_supplier = b.supplier AND a.repl_country_id = b.origin_country_id)
                               JOIN item_master c ON (a.item = c.item)
                         CROSS JOIN period
                              WHERE deactivate_date IS NULL
                                AND sku_projection_ind = 'Y'
                                AND auto_po != 'N'
                                AND c.item_parent = C_rec.item_parent
                                ),
                      wks AS (SELECT DISTINCT item_parent, wh
                                FROM wd_gtt_order_wksht
                               WHERE item_parent = C_rec.item_parent
                            GROUP BY item_parent, wh),
                      isc AS (SELECT item, supplier, origin_country_id, NVL(lead_time,0) lead_time
                                FROM item_supp_country)
                (SELECT DISTINCT iem.item, fr.loc
                   FROM wd_contract cnt
                   JOIN wks ON (cnt.item = wks.item_parent)  -- one-to-many
                   JOIN item_master iem ON (cnt.item = iem.item_parent)
                   JOIN fr ON (iem.item = fr.item AND cnt.chain = fr.chain)
                   JOIN isc ON (fr.item = isc.item AND fr.primary_repl_supplier = isc.supplier AND fr.repl_country_id = isc.origin_country_id)
                  WHERE iem.item_parent = C_rec.item_parent
                    AND (cnt.contract_moq, cnt.length_of_contract, fr.auto_po, fr.review_cycle, isc.lead_time) IN
                        (SELECT contract_moq, length_of_contract, auto_po, review_cycle, lead_time
                           FROM wd_contract cnt
                           JOIN wks ON (cnt.item = wks.item_parent)  -- one-to-many
                           JOIN item_master iem ON (cnt.item = iem.item_parent)
                           JOIN fr ON (iem.item = fr.item AND cnt.chain = fr.chain)
                           JOIN isc ON (fr.item = isc.item AND fr.primary_repl_supplier = isc.supplier AND fr.repl_country_id = isc.origin_country_id)
                          WHERE fr.item = C_rec.item
                            AND fr.loc = C_rec.wh) ) ) src
              ON (src.item = dest.item AND src.loc = dest.loc)
            WHEN MATCHED
            THEN UPDATE SET prnt_cnt = 'Y'
        WHEN NOT MATCHED
            THEN INSERT (item,     loc,     prnt_cnt)
                 VALUES (src.item, src.loc, 'Y');

         OPEN C_num_shared_locs('PRNT_CNT');
         FETCH C_num_shared_locs INTO L_num_shared;
         CLOSE C_num_shared_locs;
         if L_num_shared > 1 then
            L_shared_prnt_cnt_moq := 'SHARED';
         else
            L_shared_prnt_cnt_moq := 'NOT';
         end if;
         L_shared_prnt_cnt_moq := NVL(L_shared_prnt_cnt_moq, 'NOT');

         if C_rec.moq_grouping = 4 then
            MERGE INTO wd_gtt_sharing dest
             USING (WITH fr AS (SELECT a.item, a.loc, a.chain, a.primary_repl_supplier, a.repl_country_id, a.auto_po, a.review_cycle
                                  FROM wd_fill_rate a
                                  JOIN item_supp_country b ON (a.item = b.item AND a.primary_repl_supplier = b.supplier AND a.repl_country_id = b.origin_country_id)
                                  JOIN item_master c ON (a.item = c.item)
                            CROSS JOIN period
                                 WHERE deactivate_date IS NULL
                                   AND sku_projection_ind = 'Y'
                                   AND auto_po != 'N'
                                   AND c.item_parent = C_rec.item_parent),
                         wks AS (SELECT DISTINCT item_parent, wh
                                   FROM wd_gtt_order_wksht
                                  WHERE item_parent = C_rec.item_parent
                               GROUP BY item_parent, wh),
                         isc AS (SELECT item, supplier, origin_country_id, NVL(lead_time,0) lead_time
                                   FROM item_supp_country)
                   (SELECT DISTINCT iem.item, fr.loc
                      FROM wd_moq moq
                      JOIN wks ON (moq.item = wks.item_parent)  -- one-to-many
                      JOIN item_master iem ON (moq.item = iem.item_parent)
                      JOIN fr ON (iem.item = fr.item AND moq.chain = fr.chain)
                      JOIN isc ON (fr.item = isc.item AND fr.primary_repl_supplier = isc.supplier AND fr.repl_country_id = isc.origin_country_id)
                     WHERE iem.item_parent = C_rec.item_parent
                       AND (moq.moq, fr.auto_po, fr.review_cycle, isc.lead_time) IN
                           (SELECT moq, auto_po, review_cycle, lead_time
                              FROM fr
                              JOIN item_master iem ON (fr.item = iem.item)
                              JOIN wks ON (iem.item_parent = wks.item_parent)  -- one-to-many
                              JOIN isc ON (fr.item = isc.item AND fr.primary_repl_supplier = isc.supplier AND fr.repl_country_id = isc.origin_country_id)
                             WHERE fr.item = C_rec.item
                               AND fr.loc = C_rec.wh) ) ) src
                 ON (src.item = dest.item AND src.loc = dest.loc)
               WHEN MATCHED
               THEN UPDATE SET prnt_moq = 'Y'
           WHEN NOT MATCHED
               THEN INSERT (item,     loc,     prnt_moq)
                    VALUES (src.item, src.loc, 'Y');

            SELECT NVL(MIN('EXISTS'), 'NOT') INTO L_other_location_moq
              FROM dual
             WHERE EXISTS (SELECT 1
                             FROM wd_gtt_sharing
                             JOIN item_master USING (item)
                            WHERE item_parent = C_rec.item_parent
                              AND loc <> C_rec.wh
                              AND prnt_moq = 'Y');
dbms_output.put_line('L_other_location_moq = ' || L_other_location_moq);
      end if;

      end if;

-- Is the parent MOQ shared? (groupings #2, #5)
-- If "yes", set wd_gtt_sharing.prnt_moq = Y for the item/locs
-- that are sharing the parent MOQ.
      if C_rec.moq_grouping in (2, 5) then
         MERGE INTO wd_gtt_sharing dest
          USING (WITH fr AS (SELECT a.item, a.loc, a.chain, a.primary_repl_supplier, a.repl_country_id, a.auto_po, a.review_cycle
                               FROM wd_fill_rate a
                               JOIN item_supp_country b ON (a.item = b.item AND a.primary_repl_supplier = b.supplier AND a.repl_country_id = b.origin_country_id)
                               JOIN item_master c ON (a.item = c.item)
                         CROSS JOIN period
                              WHERE deactivate_date IS NULL
                                AND sku_projection_ind = 'Y'
                                AND auto_po != 'N'
                                AND c.item_parent = C_rec.item_parent
                                ),
                      wks AS (SELECT DISTINCT item_parent, wh
                                FROM wd_gtt_order_wksht
                               WHERE item_parent = C_rec.item_parent
                            GROUP BY item_parent, wh),
                      isc AS (SELECT item, supplier, origin_country_id, NVL(lead_time,0) lead_time
                                FROM item_supp_country)
                (SELECT DISTINCT iem.item, fr.loc
                   FROM wd_moq moq
                   JOIN wks ON (moq.item = wks.item_parent)  -- one-to-many
                   JOIN item_master iem ON (moq.item = iem.item_parent)
                   JOIN fr ON (iem.item = fr.item AND moq.chain = fr.chain)
                   JOIN isc ON (fr.item = isc.item AND fr.primary_repl_supplier = isc.supplier AND fr.repl_country_id = isc.origin_country_id)
                  WHERE iem.item_parent = C_rec.item_parent
                    AND (moq.moq, fr.auto_po, fr.review_cycle, isc.lead_time) IN
                        (SELECT moq, auto_po, review_cycle, lead_time
                           FROM wd_moq moq
                           JOIN wks ON (moq.item = wks.item_parent)  -- one-to-many
                           JOIN item_master iem ON (moq.item = iem.item_parent)
                           JOIN fr ON (iem.item = fr.item AND moq.chain = fr.chain)
                           JOIN isc ON (fr.item = isc.item AND fr.primary_repl_supplier = isc.supplier AND fr.repl_country_id = isc.origin_country_id)
                          WHERE fr.item = C_rec.item
                            AND fr.loc = C_rec.wh) ) ) src
              ON (src.item = dest.item AND src.loc = dest.loc)
            WHEN MATCHED
            THEN UPDATE SET prnt_moq = 'Y'
        WHEN NOT MATCHED
            THEN INSERT (item,     loc,     prnt_moq)
                 VALUES (src.item, src.loc, 'Y');

         OPEN C_num_shared_locs('PRNT_MOQ');
         FETCH C_num_shared_locs INTO L_num_shared;
         CLOSE C_num_shared_locs;
         if L_num_shared > 1 then
            L_shared_prnt_moq := 'SHARED';
         else
            L_shared_prnt_moq := 'NOT';
         end if;

      end if;

-- The grouping level determines the types of MOQ's the current item has.
-- Items in groups 1 and 2 (those with no contracts) will be created immediately.
-- Items with a parent MOQ will be grouped and placed on a separate order
-- from those with no Parent MOQ. Items with contracts will all be grouped
-- together, regardless of the type of contract (parent, transaction, or
-- both).  All items with contract orders (i.e. orders in the future) will
-- be created together, grouped by the date.

dbms_output.put_line('item = ' || C_rec.item || ' moq_group = ' || C_rec.moq_grouping || '; L_shared_prnt_cnt_moq = ' || L_shared_prnt_cnt_moq || '; L_other_location_moq = ' || L_other_location_moq);
      if L_sup_status = 'I' then
         L_rejection_reason := 'INACTIVE_SUPPLIER';

      elsif C_rec.orderable_ind = 'N' then
         L_rejection_reason := 'ITEM_NOT_ORDERABLE';

-- |
-- | No MOQ's #1
-- |
      elsif C_rec.moq_grouping = 1 then
-- Add the item to the order only if its needs are greater than zero.
dbms_output.put('--Adding item / loc ' || C_rec.item || ' / ' || C_rec.wh || '(' || L_loc_type || ') to RIB Order detail rec #');

         if C_rec.needs_bundled > 0 then
            L_orderdtl_REC := WD_orderdtl_REC(       C_rec.item,           -- REQ item              VARCHAR2(25),
                                                     C_rec.wh,             -- REQ location          NUMBER(10),
                                                     NULL,                 -- ... unit_cost         NUMBER(20,4),
                                                     NULL,                 -- ... ref_item          VARCHAR2(25),
                                                     C_rec.repl_country_id, -- ... origin_country_id VARCHAR2(3),
                                                     NULL,                 -- ... supp_pack_size    NUMBER(12,4),
                                                     C_rec.needs_bundled,  -- REQ qty_ordered       NUMBER(12,4),
                                                     'W',                  -- REQ location_type     VARCHAR2(1),
                                                     NULL,                 -- ... cancel_ind        VARCHAR2(1),
                                                     NULL);                -- ... reinstate_ind     VARCHAR2(1),

            L_orderdtl_TBL.EXTEND();
            L_orderdtl_TBL(L_orderdtl_TBL.COUNT) := L_orderdtl_REC;
dbms_output.put(L_orderdtl_TBL.COUNT || ' order rowID array pos #');
-- Keep track of which items are being added to the order so we can
-- update the wd_order_model_head row with the order number the item
-- was added to.
            LT_order_rowid.EXTEND();
            LT_order_rowid(LT_order_rowid.COUNT) := C_rec.order_model_head_rowid;
dbms_output.put_line(LT_order_rowid.COUNT);
         else
dbms_output.put_line('Rejected!');
            L_rejection_reason := 'NO_NEEDS';
            -- There is no Item Parent MOQ, and there is no Item Parent Contract MOQ,
            -- and there is no Transaction Item Contract MOQ, BUT bundled needs <= 0
         end if;

-- |
-- | parent_moq Only #2
-- |
      elsif C_rec.moq_grouping = 2 then
-- If the item's parent MOQ is greater than the needs of all the siblings
-- bundled together over the bundling period (defined on WD_SYSTEM_OPTIONS
-- and calculated in wd_ordermodel) then the item will not be added to an
-- order.

         OPEN C_parent_needs_week_one('PRNT_MOQ');
         FETCH C_parent_needs_week_one INTO L_parent_needs_all_loc;
         CLOSE C_parent_needs_week_one;

dbms_output.put_line('--Checking item ' || C_rec.item || ' (' || L_shared_prnt_moq ||  '); parent_needs_bundled=' || C_rec.parent_needs_bundled || '; parent_needs_all_whs=' || L_parent_needs_all_loc || '; MOQ=' || C_rec.parent_moq || '; parent_needs_bundled_by_item=' || C_rec.parent_needs_bundled_by_item || '; --');
         if    (L_shared_prnt_moq != 'SHARED' and C_rec.parent_needs_bundled >= C_rec.parent_moq and C_rec.parent_needs_bundled_by_item > 0)
            or (L_shared_prnt_moq  = 'SHARED' and L_parent_needs_all_loc >= C_rec.parent_moq and C_rec.parent_needs_bundled_by_item > 0) then
            L_orderdtl_REC := WD_orderdtl_REC(       C_rec.item,           -- REQ item              VARCHAR2(25),
                                                     C_rec.wh,             -- REQ location          NUMBER(10),
                                                     NULL,                 -- ... unit_cost         NUMBER(20,4),
                                                     NULL,                 -- ... ref_item          VARCHAR2(25),
                                                     C_rec.repl_country_id, -- ... origin_country_id VARCHAR2(3),
                                                     NULL,                 -- ... supp_pack_size    NUMBER(12,4),
                                                     C_rec.parent_needs_bundled_by_item,  -- REQ qty_ordered       NUMBER(12,4),
                                                     'W',                  -- REQ location_type     VARCHAR2(1),
                                                     NULL,                 -- ... cancel_ind        VARCHAR2(1),
                                                     NULL);                 -- ... reinstate_ind     VARCHAR2(1),

            L_orderdtl_TBL.EXTEND();
            L_orderdtl_TBL(L_orderdtl_TBL.COUNT) := L_orderdtl_REC;
-- Keep track of which items are being added to the order so we can
-- update the wd_order_model_head row with the order number the item
-- was added to.
            LT_order_rowid.EXTEND();
            LT_order_rowid(LT_order_rowid.COUNT) := C_rec.order_model_head_rowid;
         else
            if    (L_shared_prnt_moq != 'SHARED' and C_rec.parent_needs_bundled_by_item > 0)
               or (L_shared_prnt_moq  = 'SHARED' and C_rec.parent_needs_bundled_by_item > 0) then
               L_rejection_reason := 'BIG_PRNT_MOQ';
               -- There is an Item Parent MOQ, and there is no Item Parent Contract MOQ,
               -- and there is no Transaction Item Contract MOQ,
               -- BUT the item parent MOQ > parent item needs
            else
            L_rejection_reason := 'NO_NEEDS';
            -- There is no Item Parent MOQ, and there is no Item Parent Contract MOQ,
            -- and there is no Transaction Item Contract MOQ, BUT bundled needs <= 0
            end if;
         end if;

-- |
-- | item_contract_moq Only #3
-- |
      elsif C_rec.moq_grouping = 3 then
-- Get the total needs of the item over the length defined by the contract
         if L_shared_tran_cnt_moq = 'SHARED' then
dbms_output.put('SHARED');
            OPEN C_tran_needs_all_wh(C_rec.item, L_vdate + C_rec.item_length_of_contract);
            FETCH C_tran_needs_all_wh into L_total_needs;
            CLOSE C_tran_needs_all_wh;
         else
dbms_output.put('NOT SHARED');
            OPEN C_transaction_needs(C_rec.item, C_rec.wh, L_vdate + C_rec.item_length_of_contract);
            FETCH C_transaction_needs into L_total_needs;
            CLOSE C_transaction_needs;
         end if;

         L_contract_moq := C_rec.item_contract_moq;

dbms_output.put('--Checking item ' || C_rec.item || '; total needs=' || L_total_needs || '; contract ends=' || to_char(L_vdate + C_rec.item_length_of_contract,'DD-MON-YY') || '; item contract MOQ=' || L_contract_moq || '; all week 1 needs=' || L_all_week_one_needs || '; --');
         if L_shared_tran_cnt_moq = 'SHARED' and L_total_needs >= L_contract_moq then
            if L_all_week_one_needs > 0 then
               INSERT INTO wd_gtt_future_orders (item_parent,
                                                 item,
                                                 repl_country_id,
                                                 needs_bundled,
                                                 eow_date,
                                                 order_model_head_rowid,
                                                 loc,
                                                 chain,
                                                 source_wh)
                                          SELECT NULL,                  -- The list of needs of the
                                                 item,                  -- Transaction-level item over
                                                 C_rec.repl_country_id, -- the period limited by the contract
                                                 needs_bundled,
                                                 eow_date,
                                                 C_rec.order_model_head_rowid,
                                                 loc,
                                                 C_rec.chain,
                                                 L_source_wh
                                            FROM wd_item_bundle
                                           WHERE item = C_rec.item
                                             AND loc = C_rec.wh
                                             AND needs_bundled > 0
                                             AND EXISTS (SELECT 1
                                                           FROM wd_item_bundle    -- Only create future order when there is a need in first review cycle
                                                          WHERE item = C_rec.item
                                                            AND week_no = 1
                                                            AND needs_bundled > 0)
                                             AND eow_date <= (SELECT MIN(next_eow_date)
                                                                FROM (SELECT eow_date,
                                                                             LEAD(eow_date) OVER (ORDER BY week_no) next_eow_date,
                                                                             running_total,
                                                                             LEAD(running_total) OVER (ORDER BY week_no) next_total
                                                                        FROM (SELECT 'x' item,              -- Need this "dummy" record
                                                                                     0 loc,                 -- so that if the needs are
                                                                                     0 week_no,             -- met in the first week the
                                                                                     sysdate eow_date,      -- "Between" clause in the
                                                                                     0 needs_bundled,       -- WHERE will detect that the
                                                                                     0 running_total        -- MOQ was met
                                                                                FROM dual
                                                                            UNION ALL
                                                                              SELECT item,
                                                                                     loc,
                                                                                     week_no,
                                                                                     eow_date,
                                                                                     needs_bundled,
                                                                                     NVL(SUM(needs_bundled) OVER (ORDER BY week_no RANGE BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW),0) running_total
                                                                                FROM wd_item_bundle
                                                                               WHERE item = C_rec.item
                                                                                 AND needs_bundled > 0
                                                                                 AND (item, loc) in (SELECT item, loc FROM wd_gtt_sharing WHERE tran_cnt = 'Y')
                                                                                 AND EXISTS (SELECT 1
                                                                                               FROM wd_item_bundle    -- Only create future order when there is a need in first review cycle
                                                                                              WHERE week_no = 1
                                                                                                AND item = C_rec.item
                                                                                                AND needs_bundled > 0)
                                                                             )
                                                                     )
                                                               WHERE next_eow_date <= L_vdate + C_rec.item_length_of_contract
                                                                 AND running_total <= L_contract_moq AND L_contract_moq <= next_total);
               L_future_rows := SQL%ROWCOUNT;
               OPEN C_future_order_count(C_rec.item, C_rec.wh);
               FETCH C_future_order_count INTO L_future_row_count;
               CLOSE C_future_order_count;
               if L_future_row_count = 0 then
                  L_rejection_reason := 'BIG_TC';
               end if;
            else
               L_rejection_reason := 'NO_WEEK1_SHARED';
               -- There is no Item Parent MOQ and no Item Parent Contract MOQ;
               -- there is a Transaction Item Contract MOQ, AND the item contract
               -- MOQ < total item needs over period defined by the contract BUT no week 1 need
dbms_output.put_line('Rejected order');
            end if;
dbms_output.put_line('Added ' || L_future_rows || ' orders');
         elsif L_shared_tran_cnt_moq != 'SHARED' and L_total_needs >= L_contract_moq then
            if C_rec.needs_bundled > 0 then
               INSERT INTO wd_gtt_future_orders (item_parent,
                                                 item,
                                                 repl_country_id,
                                                 needs_bundled,
                                                 eow_date,
                                                 order_model_head_rowid,
                                                 loc,
                                                 chain,
                                                 source_wh)
                                          SELECT NULL,                  -- The list of needs of the
                                                 item,                  -- Transaction-level item over
                                                 C_rec.repl_country_id, -- the period limited by the contract
                                                 needs_bundled,
                                                 eow_date,
                                                 C_rec.order_model_head_rowid,
                                                 C_rec.wh,
                                                 C_rec.chain,
                                                 L_source_wh
                                            FROM (SELECT item,
                                                         needs_bundled,
                                                         eow_date,
                                                         NVL(SUM(needs_bundled) OVER (ORDER BY week_no ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING),0) prev_running_total
                                                    FROM wd_item_bundle
                                                   WHERE item = C_rec.item
                                                     AND loc = C_rec.wh
                                                     AND needs_bundled > 0
                                                     AND eow_date <= L_vdate + C_rec.item_length_of_contract)
                                           WHERE L_contract_moq > prev_running_total;
               L_future_rows := SQL%ROWCOUNT;
               OPEN C_future_order_count(C_rec.item, C_rec.wh);
               FETCH C_future_order_count INTO L_future_row_count;
               CLOSE C_future_order_count;
               if L_future_row_count = 0 then
                  L_rejection_reason := 'BIG_TC';
               end if;
dbms_output.put_line('Added ' || L_future_rows || ' orders');

            else
               L_rejection_reason := 'NO_NEEDS_NOTSHARED';
               -- There is no Item Parent MOQ and no Item Parent Contract MOQ;
               -- there is a Transaction Item Contract MOQ, AND the item contract
               -- MOQ < total item needs over period defined by the contract BUT no week 1 need
dbms_output.put_line('Rejected order');
            end if;
         else
            L_rejection_reason := 'BIG_TC';
            -- There is no Item Parent MOQ, and there is no Item Parent Contract MOQ,
            -- and there is a Transaction Item Contract MOQ, BUT the item contract
            -- MOQ > total item needs over period defined by the contract
dbms_output.put_line('Rejected order');
         end if;

-- | #4
-- | parent_contract_moq, which is not Shared
-- | OR
-- | Parent Contract MOQ that is shared, and there is no Parent MOQ at any other location
-- |
      elsif C_rec.moq_grouping = 4 AND (   (L_shared_prnt_cnt_moq =  'SHARED' AND L_other_location_moq <> 'EXISTS')
                                         OR (L_shared_prnt_cnt_moq <> 'SHARED') ) then

-- Get the total needs of the parent-level item over the period limited by the contract
-- Since siblings will be grouped together, check the previous parent to see if the total
-- was calculated for the previous item.
         if L_shared_prnt_cnt_moq = 'SHARED' then
            OPEN C_parent_needs(C_rec.item_parent, NULL, L_vdate + C_rec.parent_length_of_contract);
            FETCH C_parent_needs into L_total_needs;
            CLOSE C_parent_needs;
         else
            OPEN C_parent_needs(C_rec.item_parent, C_rec.wh, L_vdate + C_rec.parent_length_of_contract);
            FETCH C_parent_needs into L_total_needs;
            CLOSE C_parent_needs;
         end if;

         L_contract_moq := C_rec.parent_contract_moq;

         OPEN C_parent_needs_week_one('PRNT_CNT');
         FETCH C_parent_needs_week_one INTO L_parent_needs_all_loc;
         CLOSE C_parent_needs_week_one;

dbms_output.put_line('--Checking parent/item ' || C_rec.item_parent || '/' || C_rec.item || '; total needs across all siblings=' || L_total_needs || '; contract ends=' || to_char(L_vdate + C_rec.parent_length_of_contract,'DD-MON-YY') || '; parent contract MOQ=' || L_contract_moq);
dbms_output.put_line('--L_shared_prnt_cnt_moq = ' || L_shared_prnt_cnt_moq || '; C_rec.parent_needs_bundled = ' || C_rec.parent_needs_bundled || '; L_parent_needs_all_loc = ' || L_parent_needs_all_loc);
dbms_output.put_line('--This parent = ' || C_rec.item_parent || '; previous parent = ' || C_rec.prev_parent || '; order created for parent = ' || L_last_order_parent);
dbms_output.put_line('--Parent Contract MOQ = ' || C_rec.parent_contract_moq || '; total parent needs = ' || L_total_needs || '; total needs bundled = ' || C_rec.parent_needs_bundled);

-- The item and all its siblings will be added to the order and
-- future orders will be created only if the total needs exceed
-- the parent contract MOQ.
         if    (L_shared_prnt_cnt_moq != 'SHARED' and C_rec.parent_needs_bundled = 0)
            or (L_shared_prnt_cnt_moq  = 'SHARED' and L_parent_needs_all_loc = 0) then
               L_rejection_reason := 'NO_NEEDS';
               -- There is no Item Parent MOQ and no Item Parent Contract MOQ;
               -- there is a Transaction Item Contract MOQ, AND the item contract
               -- MOQ < total item needs over period defined by the contract BUT no week 1 need
dbms_output.put_line('Rejected order: ' || L_rejection_reason);
         elsif (C_rec.item_parent = C_rec.prev_parent AND C_rec.item_parent = L_last_order_parent) OR L_total_needs >= C_rec.parent_contract_moq then
            insert into wd_gtt_future_orders (item_parent,
                                              item,
                                              repl_country_id,
                                              needs_bundled,
                                              eow_date,
                                              order_model_head_rowid,
                                              loc,
                                              chain,
                                              source_wh)
                                       SELECT ipb.item_parent,              -- the list of needs of the
                                              ipb.item,                     -- transaction-level item over
                                              C_rec.repl_country_id,        -- the period limited by the
                                              ipb.needs_bundled,            -- contract, bundled for parent-level
                                              ipb.eow_date,
                                              omh.rowid,
                                              ipb.loc,
                                              omh.chain,
                                              L_source_wh
                                         FROM wd_item_parent_bundle ipb
                                         JOIN wd_order_model_head omh ON (ipb.item = omh.item AND ipb.loc = omh.loc)
                                        WHERE ipb.item = C_rec.item
                                          AND ipb.loc = C_rec.wh
                                          AND ipb.needs_bundled > 0
                                          AND (ipb.item, ipb.eow_date, ipb.loc) NOT IN (SELECT item, eow_date, loc
                                                                                          FROM wd_gtt_future_orders)
                                          AND EXISTS (SELECT 1
                                                        FROM wd_item_parent_bundle    -- Only create future order when there is a need in week 1
                                                        JOIN (SELECT item, loc FROM wd_gtt_sharing WHERE prnt_cnt = 'Y') USING (item, loc)
                                                       WHERE week_no = 1
                                                         AND needs_bundled > 0)
                                          AND ipb.eow_date <= (SELECT MIN(next_eow_date)
                                                                 FROM (SELECT eow_date,
                                                                              LEAD(eow_date) OVER (ORDER BY week_no) next_eow_date,
                                                                              running_total,
                                                                              LEAD(running_total) OVER (ORDER BY week_no) next_total
                                                                         FROM (SELECT 0 week_no,             -- Need this "dummy" record so that if the needs are
                                                                                      sysdate eow_date,      -- met in the first week the "Between" clause in the
                                                                                      0 needs_bundled,
                                                                                      0 running_total        -- WHERE will detect that the MOQ was met
                                                                                 FROM dual
                                                                             UNION ALL
                                                                               SELECT week_no,
                                                                                      eow_date,
                                                                                      needs_bundled,
                                                                                      NVL(SUM(needs_bundled) OVER (ORDER BY week_no RANGE BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW),0) running_total
                                                                                 FROM (SELECT item_parent,
                                                                                              loc,
                                                                                              week_no,
                                                                                              eow_date,
                                                                                              SUM(needs_bundled) needs_bundled
                                                                                         FROM wd_item_parent_bundle
                                                                                        WHERE item_parent = C_rec.item_parent
                                                                                          AND (item, loc) in (SELECT item, loc FROM wd_gtt_sharing WHERE prnt_cnt = 'Y')
                                                                                          AND (item_parent) IN (SELECT item_parent
                                                                                                           FROM wd_item_parent_bundle    -- Only create future order when there is a need in week 1
                                                                                                           JOIN (SELECT item, loc FROM wd_gtt_sharing WHERE prnt_cnt = 'Y') USING (item, loc)
                                                                                                          WHERE week_no = 1
                                                                                                            AND needs_bundled > 0)
                                                                                     GROUP BY item_parent, loc, week_no, eow_date)
                                                                                WHERE item_parent = C_rec.item_parent
                                                                                  AND loc = DECODE(L_shared_prnt_cnt_moq, 'SHARED', loc, C_rec.wh)
                                                                                  AND needs_bundled > 0))
                                                                WHERE next_eow_date <= L_vdate + C_rec.parent_length_of_contract
                                                                  AND (L_contract_moq >= running_total AND L_contract_moq <= next_total));
            L_future_rows := SQL%ROWCOUNT;
dbms_output.put_line('Added ' || L_future_rows || ' future orders; wh=' || C_rec.wh || 'last eow_date=' || to_char(L_vdate + C_rec.parent_length_of_contract,'DD-MON-YY') || '; contract MOQ=' || L_contract_moq || 'Parent Contract ' || L_shared_prnt_cnt_moq);
            OPEN C_future_order_count(C_rec.item, C_rec.wh);
            FETCH C_future_order_count INTO L_future_row_count;
            CLOSE C_future_order_count;
            if L_future_row_count = 0 then
               L_rejection_reason := 'BIG_PC';
--               L_last_order_parent := NULL;
--            else
               L_last_order_parent := C_rec.item_parent;
            end if;
         else
            L_rejection_reason := 'BIG_PC';
            -- There is no Item Parent MOQ, and there is an Item Parent Contract MOQ,
            -- and there is no Transaction Item Contract MOQ, BUT the parent contract
            -- MOQ > total needs of all items of the parent over the period defined by
            -- the contract
dbms_output.put_line('Rejected order');
         end if;

-- |
-- | parent_moq AND parent_contract_moq #5
-- |
      elsif C_rec.moq_grouping = 5 OR
            (C_rec.moq_grouping = 4 AND L_shared_prnt_cnt_moq = 'SHARED' AND L_other_location_moq = 'EXISTS') then

-- Get the total needs of the parent-level item over the period limited by the contract
-- Only include weeks where needs exceed MOQ.
         if L_shared_prnt_moq = 'SHARED' and L_shared_prnt_cnt_moq = 'SHARED' then
            dbms_output.put_line('--1-Parent MOQ is ' || L_shared_prnt_moq || ', Parent Contract MOQ is ' || L_shared_prnt_cnt_moq);
         elsif L_shared_prnt_moq = 'SHARED' and L_shared_prnt_cnt_moq != 'SHARED' then
            dbms_output.put_line('--2-Parent MOQ is ' || L_shared_prnt_moq || ', Parent Contract MOQ is ' || L_shared_prnt_cnt_moq);
         elsif L_shared_prnt_moq != 'SHARED' and L_shared_prnt_cnt_moq = 'SHARED' then
            dbms_output.put_line('--3-Parent MOQ is ' || L_shared_prnt_moq || ', Parent Contract MOQ is ' || L_shared_prnt_cnt_moq);
         elsif L_shared_prnt_moq != 'SHARED' and L_shared_prnt_cnt_moq != 'SHARED' then
            dbms_output.put_line('--4-Parent MOQ is ' || L_shared_prnt_moq || ', Parent Contract MOQ is ' || L_shared_prnt_cnt_moq);
         end if;

         OPEN C_parent_needs_prnt_moq(C_rec.item_parent, C_rec.wh, L_vdate + C_rec.parent_length_of_contract, C_rec.parent_moq, L_shared_prnt_cnt_moq, L_shared_prnt_moq, L_enforce_moq);
         FETCH C_parent_needs_prnt_moq into L_total_needs;
         CLOSE C_parent_needs_prnt_moq;
         L_contract_moq := C_rec.parent_contract_moq;

dbms_output.put_line('--This parent = ' || C_rec.item_parent || '; previous parent = ' || C_rec.prev_parent || '; order created for parent = ' || L_last_order_parent);
dbms_output.put_line('--Parent Contract MOQ = ' || C_rec.parent_contract_moq || '; total parent needs over contract= ' || L_total_needs);
dbms_output.put_line('--Parent MOQ = ' || C_rec.parent_moq);


-- The item and all its siblings will be added to the order and
-- future orders will be created only if the total needs exceed
-- the parent contract MOQ and the bundled needs of all the
-- siblings of the item exceed the parent MOQ.
         if (C_rec.item_parent = C_rec.prev_parent AND C_rec.item_parent = L_last_order_parent) then
dbms_output.put_line('-->Parent matches parent on last order, this would have been added, just check if it has been rejected');
            if (L_total_needs < C_rec.parent_contract_moq) then
dbms_output.put_line('-->-->Rejected because total needs (' || L_total_needs || ') less than contract (' || C_rec.parent_contract_moq || ')');
               L_rejection_reason := 'BIG_PC';
            else
               OPEN C_future_order_count(C_rec.item, C_rec.wh);
               FETCH C_future_order_count INTO L_future_row_count;
               CLOSE C_future_order_count;
               if L_future_row_count = 0 then
dbms_output.put_line('-->-->Rejected because should have been added previously, but not added');
                  L_rejection_reason := 'BIG_PC';
               end if;
            end if;
         elsif (L_total_needs >= C_rec.parent_contract_moq) then
dbms_output.put_line('-->Parent does not match parent on last order, add all item and all siblings in this wh');
            insert into wd_gtt_future_orders (item_parent,
                                              item,
                                              repl_country_id,
                                              needs_bundled,
                                              eow_date,
                                              order_model_head_rowid,
                                              loc,
                                              chain,
                                              source_wh)
                                       SELECT ipb.item_parent,              -- the list of needs of the
                                              ipb.item,                     -- transaction-level item over
                                              C_rec.repl_country_id,        -- the period limited by the
                                              ipb.needs_bundled,            -- contract, bundled for parent-level
                                              ipb.eow_date,
                                              omh.rowid,
                                              ipb.loc,
                                              omh.chain,
                                              L_source_wh
                                         FROM wd_item_parent_bundle ipb
                                         JOIN wd_order_model_head omh ON (ipb.item = omh.item AND ipb.loc = omh.loc)
                                        WHERE (ipb.item, ipb.loc) IN (SELECT item, loc FROM wd_gtt_sharing WHERE prnt_cnt = 'Y' AND prnt_moq = 'Y')
                                          AND ipb.needs_bundled > 0
                                          AND (ipb.item, ipb.eow_date, ipb.loc) NOT IN (SELECT item, eow_date, loc
                                                                                          FROM wd_gtt_future_orders)
                                          AND ipb.eow_date <= L_vdate + C_rec.parent_length_of_contract
                                          AND (ipb.item_parent, ipb.loc) IN (SELECT item_parent, loc
                                                                               FROM (SELECT item_parent, loc,
                                                                                            SUM(needs_bundled) OVER (PARTITION BY chain) chain_needs,
                                                                                            SUM(needs_bundled) OVER (PARTITION BY item_parent) total_needs
                                                                                       FROM wd_item_parent_bundle
                                                                                       JOIN wd_fill_rate USING (item, loc)
                                                                                       JOIN (SELECT item, loc FROM wd_gtt_sharing WHERE prnt_cnt = 'Y' AND prnt_moq = 'Y') USING (item, loc)
                                                                                      WHERE week_no = 1
                                                                                       AND item_parent = C_rec.item_parent)
                                                                               WHERE (L_shared_prnt_moq <> 'SHARED' AND chain_needs >= NVL(C_rec.parent_moq,0))
                                                                                  OR ((L_shared_prnt_moq =  'SHARED' OR L_shared_prnt_cnt_moq = 'SHARED') AND total_needs >= NVL(C_rec.parent_moq,0))
                                                                              )
                                          AND (
                                                  ( L_enforce_moq = 'NO' )
                                               OR ( L_enforce_moq = 'YES' AND
                                                     NOT EXISTS (SELECT 1
                                                                   FROM (SELECT item_parent, loc, week_no,
                                                                                SUM(needs_bundled) OVER (PARTITION BY chain, week_no ORDER BY week_no) chain_needs,
                                                                                SUM(needs_bundled) OVER (PARTITION BY item_parent, week_no ORDER BY week_no) total_needs
                                                                           FROM wd_item_parent_bundle
                                                                           JOIN wd_fill_rate USING (item, loc)
                                                                           JOIN (SELECT item, loc FROM wd_gtt_sharing WHERE prnt_cnt = 'Y' AND prnt_moq = 'Y') USING (item, loc)
                                                                          WHERE eow_date <= L_vdate + C_rec.parent_length_of_contract
                                                                           ) a
                                                                   WHERE (    (   (L_shared_prnt_moq <> 'SHARED'  AND a.chain_needs < NVL(C_rec.parent_moq, 0))
                                                                               OR (L_shared_prnt_moq =  'SHARED'  AND a.total_needs < NVL(C_rec.parent_moq, 0)))
                                                                          AND (week_no <= (SELECT MIN(week_no)
                                                                                             FROM (SELECT week_no,
                                                                                                          NVL(SUM(needs_bundled) OVER (PARTITION BY item_parent ORDER BY eow_date RANGE BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW),0) running_total
                                                                                                     FROM wd_item_parent_bundle
                                                                                                     JOIN (SELECT item, loc FROM wd_gtt_sharing WHERE prnt_cnt = 'Y' AND prnt_moq = 'Y') USING (item, loc)
                                                                                                    WHERE eow_date <= L_vdate + C_rec.parent_length_of_contract
                                                                                           ) WHERE running_total >= L_contract_moq))
                                                                         )
                                                                     AND (    ipb.item_parent = a.item_parent
                                                                          AND ipb.loc = a.loc
                                                                          AND ipb.week_no = a.week_no)
                                                                   )
                                                  )
                                             )
                                          AND exists (SELECT 1
                                                        FROM wd_item_parent_bundle
                                                        JOIN (SELECT item, loc FROM wd_gtt_sharing WHERE prnt_cnt = 'Y' AND prnt_moq = 'Y') USING (item, loc)
                                                       WHERE week_no = 1
                                                         AND item_parent = C_rec.item_parent
                                                         AND needs_bundled > 0);
            L_future_rows := SQL%ROWCOUNT;
dbms_output.put_line('Added ' || L_future_rows || ' future orders');

            if L_future_rows > 0 then

               SELECT SUM(needs_bundled) INTO L_total_needs
                 FROM wd_gtt_future_orders
                WHERE item_parent = C_rec.item_parent;

dbms_output.put_line('Total needs in all future orders ' || L_total_needs || '; Contract is for ' || L_contract_moq);
               if L_contract_moq > L_total_needs then
                  DELETE wd_gtt_future_orders
                   WHERE item_parent = C_rec.item_parent;
               else

                  DELETE wd_gtt_future_orders
                   WHERE item_parent = C_rec.item_parent
                     AND eow_date >= (SELECT MIN(eow_date)
                                     FROM (SELECT item,
                                                  eow_date,
                                                  loc,
                                                  running_total,
                                                  FIRST_VALUE(prev_total) OVER (PARTITION BY eow_date ORDER BY prev_total NULLS FIRST) first_prev_total
                                            FROM (SELECT item,
                                                         eow_date,
                                                         loc,
                                                         running_total,
                                                         LAG(running_total) OVER (ORDER BY eow_date) prev_total
                                                   FROM (SELECT item,
                                                                eow_date,
                                                                loc,
                                                                NVL(SUM(needs_bundled) OVER (ORDER BY eow_date RANGE BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW),0) running_total
                                                           FROM (SELECT * FROM wd_gtt_future_orders WHERE item_parent = C_rec.item_parent)
                                                         )
                                                  )
                                        ORDER BY eow_date, loc, item
                                           )
                                    WHERE first_prev_total >= L_contract_moq);

                  DELETE wd_gtt_future_orders
                   WHERE item_parent = C_rec.item_parent
                     AND loc <> C_rec.wh;

               end if;
               L_future_rows := L_future_rows - SQL%ROWCOUNT;
dbms_output.put_line('deleted some that were in excess of contract, now have ' || L_future_rows || ' future orders');
            end if;

dbms_output.put_line('Total of ' || L_future_rows || ' future orders');
            OPEN C_future_order_count(C_rec.item, C_rec.wh);
            FETCH C_future_order_count INTO L_future_row_count;
            CLOSE C_future_order_count;
            if L_future_row_count = 0 then
               L_rejection_reason := 'BIG_PC';
               L_last_order_parent := C_rec.item_parent;
            end if;
         else
            L_rejection_reason := 'BIG_PC';
dbms_output.put_line('Rejected order, reason is' || L_rejection_reason);
         end if;

-- parent_moq IS NOT NULL AND parent_contract_moq IS NULL AND item_contract_moq IS NOT NULL -- should not be possible
      elsif C_rec.moq_grouping = 6 then
            L_rejection_reason := 'INVALID_PRNT_CNT';
-- parent_moq IS NOT NULL AND parent_contract_moq IS NOT NULL AND item_contract_moq IS NOT NULL -- should not be possible
      elsif C_rec.moq_grouping = 7 then
            L_rejection_reason := 'INVALID_PRNT_CPRNT_CNT';
-- parent_moq IS NULL AND parent_contract_moq IS NOT NULL AND item_contract_moq IS NOT NULL -- should not be possible
      elsif C_rec.moq_grouping = 8 then
            L_rejection_reason := 'INVALID_CPRNT_CNT';
      else
            L_rejection_reason := 'UNHANDLED_MOQ_GROUPING';
      end if; -- MOQ Grouping

      if L_rejection_reason is NOT NULL then
dbms_output.put_line('Rejection reason = ' || L_rejection_reason);

         UPDATE wd_order_model_head
            SET rejection_reason = L_rejection_reason,
                order_no = NULL
          WHERE rowid = C_rec.order_model_head_rowid;
         L_rejection_reason := NULL;
      end if;
--dbms_output.put_line('Summary for ' || c_rec.item || '; Rejection reason is NULL; MOQ group = ' || C_rec.moq_grouping || ' Next MOQ = ' || C_rec.next_moq_grouping || '; Cur/next Source WH=' || C_rec.source_wh || '/' || C_rec.next_source_wh || '; ' || WD_orderdtl_TBL.COUNT || ' recs in current order array; ' || L_future_rows || ' in future array');


-- Process all the items in each group before creating the order.
      if (C_rec.moq_grouping != C_rec.next_moq_grouping OR NVL(C_rec.source_wh,-1) != NVL(C_rec.next_source_wh,-1)) AND L_orderdtl_TBL.COUNT > 0 then

dbms_output.put_line('call make_order 1 '||'L_vdate = ' || L_vdate || ', loc_type=' || L_loc_type);
         if not MAKE_ORDER(O_status_code,
                           O_error_message,
                           L_order_no,
                           L_primary_repl_supplier,
                           L_vdate,
                           L_lead_time,
                           L_pickup_lead_time,
                           L_lead_time_adjustment,
                           L_dept,
                           L_status,
                           L_currency_code,
                           L_terms,
                           L_edi_po_ind,
                           L_pre_mark_ind,
                           L_fob_ship_days,
                           L_fob_cancel_day_week,
                           L_loc_type,
                           L_source_wh,
                           L_orderdtl_TBL) then
            return FALSE;
         end if;

dbms_output.put_line('end make_order 1');
-- Update the wd_order_model_head records with the number of the order that
-- was created for that record.
         FORALL i IN LT_order_rowid.FIRST..LT_order_rowid.LAST
            UPDATE wd_order_model_head
               SET order_no = L_order_no,
                   rejection_reason = NULL
             WHERE rowid = LT_order_rowid(i);

         LT_order_rowid.DELETE;     -- reset the list of orders
         L_ORDERDTL_TBL := WD_ORDERDTL_TBL();

      end if;

   end loop;   -- for C_rec in C_get_order


dbms_output.put_line('Begin Future Order creation');
-- Begin Future Order creation

-- For future orders that are created for the current week, create them using today's date instead of Saturday
   UPDATE wd_gtt_future_orders
      SET eow_date = L_vdate
    WHERE eow_date = L_eow_vdate;

-- The future_order_dates cursor will return a unique list of the dates on which
-- orders related to contracts are to be created.
   for C_future_rec in C_future_order_dates loop

      LT_order_rowid.DELETE;     -- reset the list of orders
      L_orderdtl_TBL := WD_ORDERDTL_TBL();

-- This cursor will return a list of all the items that are to be ordered
-- on the selected date.
dbms_output.put_line('open c_future_order_items');
      open C_future_order_items(C_future_rec.eow_date, C_future_rec.loc, C_future_rec.source_wh);
      fetch C_future_order_items bulk collect into CL_future_order_items;
      close C_future_order_items;

dbms_output.put_line('start  c_future_order_items loop');
-- Add the list of items to the order detail structure
      for x in CL_future_order_items.FIRST..CL_future_order_items.LAST loop
            L_orderdtl_REC := WD_orderdtl_REC(       CL_future_order_items(x).item,                -- REQ item              VARCHAR2(25),
                                                     CL_future_order_items(x).loc,                 -- REQ location          NUMBER(10),
                                                     NULL,                                         -- ... unit_cost         NUMBER(20,4),
                                                     NULL,                                         -- ... ref_item          VARCHAR2(25),
                                                     CL_future_order_items(x).repl_country_id,     -- ... origin_country_id VARCHAR2(3),
                                                     NULL,                                         -- ... supp_pack_size    NUMBER(12,4),
                                                     CL_future_order_items(x).needs_bundled,       -- REQ qty_ordered       NUMBER(12,4),
                                                     'W',                                          -- REQ location_type     VARCHAR2(1),
                                                     NULL,                                         -- ... cancel_ind        VARCHAR2(1),
                                                     NULL);                                         -- ... reinstate_ind     VARCHAR2(1),

            l_orderdtl_TBL.EXTEND();
            L_orderdtl_TBL(L_orderdtl_TBL.COUNT) := L_orderdtl_REC;
-- Keep track of which items are being added to the order so we can
-- update the wd_order_model_head row with the order number the item
-- was added to.
            LT_order_rowid.EXTEND();
            LT_order_rowid(LT_order_rowid.COUNT) := CL_future_order_items(x).order_model_head_rowid;

      end loop;
dbms_output.put_line('start MAke order 2 ');
      if not MAKE_ORDER(O_status_code,
                        O_error_message,
                        L_order_no,
                        L_primary_repl_supplier,
                        C_future_rec.eow_date,
                        L_lead_time,
                        L_pickup_lead_time,
                        L_lead_time_adjustment,
                        L_dept,
                        L_status,
                        L_currency_code,
                        L_terms,
                        L_edi_po_ind,
                        L_pre_mark_ind,
                        L_fob_ship_days,
                        L_fob_cancel_day_week,
                        L_loc_type,
                        C_future_rec.source_wh,
                        L_orderdtl_TBL) then
         return FALSE;
      end if;

      FORALL i IN LT_order_rowid.FIRST..LT_order_rowid.LAST
         UPDATE wd_order_model_head
            SET order_no = L_order_no,
                rejection_reason = NULL
          WHERE rowid = LT_order_rowid(i)
            AND order_no is NULL;

-- Record the future orders that were created
      INSERT INTO wd_contract_results (item,
                                       order_date,
                                       order_qty,
                                       order_no,
                                       chain)
                               (SELECT item,
                                       eow_date,
                                       needs_bundled,
                                       L_order_no,
                                       chain
                                  FROM wd_gtt_future_orders
                                 WHERE eow_date = C_future_rec.eow_date
                                   AND loc = C_future_rec.loc
                                   AND NVL(source_wh, -1) = NVL(C_future_rec.source_wh, -1));

   end loop;
dbms_output.put_line('update wd_fill_rate');
   UPDATE wd_fill_rate
      SET last_review_date = L_last_review_date
    WHERE (item, loc) IN (SELECT item, wh FROM wd_gtt_order_wksht);

   dbms_application_info.set_session_longops(  rindex =>  L_rindex,  slno   =>  L_slno, op_name => 'wd_ordmod_pocre',  target  =>  0,  target_desc => NULL,
                 context     => 0,  sofar       => 0,  totalwork   => 0, units       => NULL );
dbms_output.put_line('end of create_order');
   return TRUE;

EXCEPTION
   when   NO_DATA_FOUND then
        dbms_output.put_line('no data found');
   when RECORD_LOCKED then
      O_error_message := sql_lib.create_msg('DELRECS_REC_LOC',
                                            L_table);
      return FALSE;
   when OTHERS then
      O_error_message := SQL_LIB.CREATE_MSG('PACKAGE_ERROR',
                                            SQLERRM,
                                            L_program,
                                            to_char(SQLCODE));
      return FALSE;

END CREATE_ORDER;

--------------------------------------------------------------------------------
END WD_ORDER_MODEL_SQL;