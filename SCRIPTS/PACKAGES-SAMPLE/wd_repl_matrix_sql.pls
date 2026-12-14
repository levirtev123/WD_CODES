create or replace package WD_REPL_MATRIX_SQL as
-------------------------------------------------------------------------------------------------
-- Module Name: WD_REPL_MATRIX_SQL.pls
-- Description: This package is used to populate repl matrix table
--
-- Modification History
-- Version Date      Developer   Issue    Description
-- ======= ========= =========== ======== =======================================================
-- 1.00    07-Nov-25 S Suresh             Initial Version.
-------------------------------------------------------------------------------------------------
lp_package_name varchar2(100) := 'WD_REPL_MATRIX_SQL';
-------------------------------------------------------------------------------------------------
   -- Function Name: LOAD_REPL_MATRIX_TO_STG
   -- Purpose:       Load the repl data from external table to staging 
   ----------------------------------------------------------------------------------------------
   FUNCTION LOAD_REPL_MATRIX_TO_STG (O_error_message  IN OUT VARCHAR2
                                    ,L_user           IN     VARCHAR2)
   RETURN BOOLEAN;
-------------------------------------------------------------------------------------------------
   -- Function Name: VALIDATE_REPL_RECORDS
   -- Purpose:       Validate the Uploaded data in staging table
   -------------------------------------------------------------------------------------------------
   FUNCTION VALIDATE_REPL_RECORDS (O_error_message  IN OUT VARCHAR2)
   RETURN BOOLEAN;
-------------------------------------------------------------------------------------------------
   -- Function Name: PROCESS_UPLOADS
   -- Purpose:       Populate repl data into the repl matrix table   -------------------------------------------------------------------------------------------------
   FUNCTION PROCESS_UPLOADS (O_error_message  IN OUT VARCHAR2
                            ,L_user           IN     VARCHAR2)
   RETURN BOOLEAN;
-------------------------------------------------------------------------------------------------
END WD_REPL_MATRIX_SQL;
