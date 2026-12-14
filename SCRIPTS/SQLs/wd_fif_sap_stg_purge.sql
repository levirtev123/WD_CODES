
WHENEVER SQLERROR EXIT SQL.SQLCODE

SET echo OFF feedback ON verify ON termout ON lines 1000 pages 0 serveroutput ON

DECLARE

BEGIN

DELETE FROM wd_fif_sap_stg
 WHERE post_vdate < (SELECT vdate - &1 FROM period);

dbms_output.put_line(CHR(10));
dbms_output.put_line('WD_FIF_SAP_STG Rows Deleted=' || sql%rowcount);

COMMIT;

DELETE FROM wd_if_tran_data_error
 WHERE create_datetime < (SELECT vdate - &1 FROM period);

dbms_output.put_line(CHR(10));
dbms_output.put_line('WD_IF_TRAN_DATA_ERROR Rows Deleted=' || sql%rowcount);

COMMIT;

END;
/
EXIT;
