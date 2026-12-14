----------------------------------------------------------------------------------------------------
-- Name: create_SYNONYM.sql
-- Desc: create SYNONYM. 
--
-- Modification History:
--
-- Vers Date      Developer       Issue     Description
-- ==== ========= =============== ========= =======================================================
-- 1.00 03-Dec-25 Suresh S        MFCS      Initial Version - REPL UPLOAD TO MATRIX TABLE
----------------------------------------------------------------------------------------------------

PROMPT;
PROMPT ====================================================================================================;
PROMPT START: create_SYNONYM
PROMPT ====================================================================================================;
PROMPT;

select TO_CHAR(SYSDATE,'DD-MON-YYYY HH24:MI:SS') "SYSDATE" from dual;

PROMPT ----------------------------------------------------------------------------------------------------;
PROMPT;

PROMPT PUBLIC SYNONYMS
CREATE OR REPLACE NONEDITIONABLE PUBLIC SYNONYM "WD_REPL_MATRIX_SQL" FOR "WDPR"."WD_REPL_MATRIX_SQL";

PROMPT --------------------------------------------------------------------------------------------;
PROMPT;

PROMPT GRANTS PERMISSIONS

PROMPT ----------------------------------------------------------------------------------------------------;
PROMPT;

PROMPT GRANTS 
GRANT EXECUTE ON "WDPR"."WD_REPL_MATRIX_SQL" TO "WDPR_APPUSER";
PROMPT --------------------------------------------------------------------------------------------;
PROMPT;



PROMPT ====================================================================================================;
PROMPT END: create_SYNONYM
PROMPT ====================================================================================================;
PROMPT;