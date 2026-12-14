create or replace PACKAGE      WD_ORDER_MODEL_SQL as

   PROCEDURE HANDLE_ERRORS(O_status_code      IN OUT   VARCHAR2,
                           IO_error_message   IN OUT   VARCHAR2,
                           I_cause            IN       VARCHAR2,
                           I_program          IN       VARCHAR2);
-----------------------------------------------------------------------------------------------
-- Name:    GET_SOH
-- Purpose: This program will return the stock-on-hand at the item/store or all stores and the
--          warehouse of the chain passed to the function. It will also return the total quantity
--          expected to arrive in up to and including the EOW date passed in. At warehouses,
--          orders will be summed; at stores allocations will be summed.
--
----------------------------------------------------------------------------
FUNCTION GET_SOH(O_error_message          IN OUT VARCHAR2,
                 O_soh                    IN OUT WD_FILL_RATE.PRES_STOCK%TYPE,
                 O_inbound                IN OUT WD_FILL_RATE.PRES_STOCK%TYPE,
                 O_all_inbound            IN OUT WD_FILL_RATE.PRES_STOCK%TYPE,
                 I_item                   IN     WD_FILL_RATE.ITEM%TYPE,
                 I_loc                    IN     WD_FILL_RATE.LOC%TYPE,
                 I_chain                  IN     WD_FILL_RATE.CHAIN%TYPE,
                 I_stock_category         IN     WD_FILL_RATE.STOCK_CATEGORY%TYPE,
                 I_eow_date               IN     DATE)
RETURN BOOLEAN;
-----------------------------------------------------------------------------------------------
-- Name:    CREATE_ORDER
-- Purpose: This program will process the records on the temporary table wd_gtt_order_wksht.
--          A new order will be created and all records on the table will inserted for the
--          order. The functionis called from the batch program wd_ordmod_pocre.pc
--
----------------------------------------------------------------------------
FUNCTION CREATE_ORDER(O_status_code       IN OUT VARCHAR2,
                      O_error_message     IN OUT VARCHAR2,
                      I_elc_ind           IN     VARCHAR2)
RETURN BOOLEAN;
-----------------------------------------------------------------------------------------------
-- Name:    CREATE_ALC
-- Purpose: This program will process the records on the work table WD_ORDER_MODEL_ALC.
--          An allocation will be created for each record on the work table. Allocations
--          will be created in the RMS allocation tables (ALLOC_HEADER v)
--          as well as the Allocations allocation tables. This function is called from
--          the Pro C program wd_ordmod_alc.pc. The work table is populated by the
--          function CREATE_ORD, called from wd_ordmod_pocre. The work table is truncated
--          prior to each run of wd_ordmod_pocre by "wd_prepost wd_ordmod_pocre pre".
--
----------------------------------------------------------------------------
--FUNCTION CREATE_ALC(O_error_message     IN OUT RTK_ERRORS.RTK_TEXT%TYPE,
--                    O_recs_processed    IN OUT NUMBER,
--                    I_commit_max_ctr    IN     NUMBER,
--                    I_dept              IN     DEPS.DEPT%TYPE)
--RETURN BOOLEAN;
----------------------------------------------------------------------------

END WD_ORDER_MODEL_SQL;