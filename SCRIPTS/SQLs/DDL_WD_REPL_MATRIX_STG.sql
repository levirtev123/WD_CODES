---------------------------------------------------------------------------------------------------
-- Name: create_WD_REPL_MATRIX_STG.sql
-- Desc: Create the WD_REPL_MATRIX_STG table.
--
-- Modification History:
--
-- Vers Date      Developer       Issue         Description
-- ==== ========= =============== ===========   =======================================================
-- 1.00 10-Nov-25 Suresh S                      Initial Version
---------------------------------------------------------------------------------------------------

PROMPT;
PROMPT ============================================================================================;
PROMPT START: create_WD_REPL_MATRIX_STG
PROMPT ============================================================================================;
PROMPT;

select TO_CHAR(SYSDATE,'DD-MON-YYYY HH24:MI:SS') "SYSDATE" from dual;

PROMPT --------------------------------------------------------------------------------------------;
PROMPT;

DECLARE
   L_exec   VARCHAR2(2000);
BEGIN
   L_exec := 'DROP TABLE WD_REPL_MATRIX_STG';
   DBMS_OUTPUT.PUT_LINE(L_exec);
   EXECUTE IMMEDIATE L_exec;
EXCEPTION
   when OTHERS then
      -- If table does not exist then do not display error message
      if SQLCODE != -942 then
         raise;
      end if;
END;
/

PROMPT --------------------------------------------------------------------------------------------;
PROMPT;

PROMPT CREATE WD_REPL_MATRIX_STG

CREATE TABLE  "WDPR"."WD_REPL_MATRIX_STG" 
     (	"LOCATION" NUMBER(10,0), 
	"ITEM" VARCHAR2(25), 
	"LOC_TYPE" VARCHAR2(6), 
	"ITEM_PARENT" VARCHAR2(25), 
	"DEPT" NUMBER(10,0), 
	"CLASS" NUMBER(10,0), 
	"SUBCLASS" NUMBER(10,0), 
	"REVIEW_CYCLE" VARCHAR2(6), 
	"ACTIVATE_DATE" VARCHAR2(10), 
	"DEACTIVATE_DATE" VARCHAR2(6), 
	"PRES_STOCK" NUMBER(10,2), 
	"LAST_REVIEW_DATE" DATE, 
	"NEXT_REVIEW_DATE" DATE, 
	"CREATE_DATETIME" DATE, 
	"LAST_UPDATE_DATETIME" DATE, 
	"LAST_UPDATE_ID" VARCHAR2(100), 
	"ERR_MSG" VARCHAR2(2500), 
	"PROCESSED_IND" VARCHAR2(1)
   );

PROMPT --------------------------------------------------------------------------------------------;
PROMPT;

PROMPT PUBLIC SYNONYM
CREATE OR REPLACE NONEDITIONABLE PUBLIC SYNONYM "WD_REPL_MATRIX_STG" FOR "WDPR"."WD_REPL_MATRIX_STG";

PROMPT --------------------------------------------------------------------------------------------;
PROMPT;

PROMPT GRANTS PERMISSIONS

GRANT UPDATE ON "WDPR"."WD_REPL_MATRIX_STG" TO "WDPR_DML_ROLE";
GRANT SELECT ON "WDPR"."WD_REPL_MATRIX_STG" TO "WDPR_DML_ROLE";
GRANT INSERT ON "WDPR"."WD_REPL_MATRIX_STG" TO "WDPR_DML_ROLE";
GRANT DELETE ON "WDPR"."WD_REPL_MATRIX_STG" TO "WDPR_DML_ROLE";

GRANT INSERT ON "WDPR"."WD_REPL_MATRIX_STG" TO WDPR_APPUSER;
GRANT UPDATE ON "WDPR"."WD_REPL_MATRIX_STG" TO WDPR_APPUSER;
GRANT DELETE ON "WDPR"."WD_REPL_MATRIX_STG" TO WDPR_APPUSER;
GRANT SELECT ON "WDPR"."WD_REPL_MATRIX_STG" TO WDPR_APPUSER;


PROMPT --------------------------------------------------------------------------------------------;
PROMPT;

PROMPT DESCRIBE WD_REPL_MATRIX_STG
PROMPT;
DESC WD_REPL_MATRIX_STG

PROMPT ============================================================================================;
PROMPT END: create_WD_REPL_MATRIX_STG
PROMPT ============================================================================================;
PROMPT;
PROMPT;