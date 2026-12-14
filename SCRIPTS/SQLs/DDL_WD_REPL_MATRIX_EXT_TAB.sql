---------------------------------------------------------------------------------------------------
-- Name: create_WD_REPL_MATRIX_EXT_TAB.sql
-- Desc: Create WD_REPL_MATRIX_EXT_TAB table.
--
-- Modification History:
--
-- Vers Date      Developer       Issue         Description
-- ==== ========= =============== ===========   =======================================================
-- 1.00 10-Nov-25 Suresh S                      Initial Version
---------------------------------------------------------------------------------------------------

PROMPT;
PROMPT ============================================================================================;
PROMPT START: create_WD_REPL_MATRIX_EXT_TAB
PROMPT ============================================================================================;
PROMPT;

select TO_CHAR(SYSDATE,'DD-MON-YYYY HH24:MI:SS') "SYSDATE" from dual;

PROMPT --------------------------------------------------------------------------------------------;
PROMPT;

DECLARE
   L_exec   VARCHAR2(2000);
BEGIN
   L_exec := 'DROP TABLE WD_REPL_MATRIX_EXT_TAB';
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

PROMPT CREATE WD_REPL_MATRIX_EXT_TAB

CREATE TABLE  "WDPR"."WD_REPL_MATRIX_EXT_TAB" 
 (	"STORE" CHAR(10), 
	"ITEM" CHAR(25), 
	"PQ" CHAR(10), 
	"ACTIVATE_DATE" CHAR(10)
   ) 
   ORGANIZATION EXTERNAL 
    ( TYPE ORACLE_LOADER
      DEFAULT DIRECTORY "WD_INTERFACE_DATA"
      ACCESS PARAMETERS
      ( RECORDS DELIMITED BY NEWLINE
	  SKIP 1
      BADFILE WD_INTERFACE_LOGS:'ItemRanging.bad'
      DISCARDFILE WD_INTERFACE_LOGS:'ItemRanging.dsc'
      LOGFILE WD_INTERFACE_LOGS:'ItemRanging.log'
      FIELDS TERMINATED BY '|'
      MISSING FIELD VALUES ARE NULL
      REJECT ROWS WITH ALL NULL FIELDS
      (
        
	    STORE CHAR(10),
		ITEM CHAR(25), 
		PQ CHAR(10),
		ACTIVATE_DATE CHAR(10)
      )
                   )
      LOCATION
       ( "WD_INTERFACE_DATA":'ItemRanging.csv'
       )
    )
   REJECT LIMIT UNLIMITED;

PROMPT --------------------------------------------------------------------------------------------;
PROMPT;

PROMPT PUBLIC SYNONYM
CREATE OR REPLACE NONEDITIONABLE PUBLIC SYNONYM "WD_REPL_MATRIX_EXT_TAB" FOR "WDPR"."WD_REPL_MATRIX_EXT_TAB";

PROMPT --------------------------------------------------------------------------------------------;
PROMPT;

PROMPT GRANTS PERMISSIONS

GRANT UPDATE ON "WDPR"."WD_REPL_MATRIX_EXT_TAB" TO "WDPR_DML_ROLE";
GRANT SELECT ON "WDPR"."WD_REPL_MATRIX_EXT_TAB" TO "WDPR_DML_ROLE";
GRANT INSERT ON "WDPR"."WD_REPL_MATRIX_EXT_TAB" TO "WDPR_DML_ROLE";
GRANT DELETE ON "WDPR"."WD_REPL_MATRIX_EXT_TAB" TO "WDPR_DML_ROLE";

GRANT INSERT ON "WDPR"."WD_REPL_MATRIX_EXT_TAB" TO "WDPR_APPUSER";
GRANT UPDATE ON "WDPR"."WD_REPL_MATRIX_EXT_TAB" TO "WDPR_APPUSER";
GRANT DELETE ON "WDPR"."WD_REPL_MATRIX_EXT_TAB" TO "WDPR_APPUSER";
GRANT SELECT ON "WDPR"."WD_REPL_MATRIX_EXT_TAB" TO "WDPR_APPUSER";


PROMPT --------------------------------------------------------------------------------------------;
PROMPT;

PROMPT DESCRIBE WD_REPL_MATRIX_EXT_TAB
PROMPT;
DESC WD_REPL_MATRIX_EXT_TAB

PROMPT ============================================================================================;
PROMPT END: WD_REPL_MATRIX_EXT_TAB
PROMPT ============================================================================================;
PROMPT;
PROMPT;