
WHENEVER SQLERROR EXIT SQL.SQLCODE

SET echo OFF feedback ON verify ON termout ON lines 1000 pages 0 serveroutput ON

DECLARE

BEGIN

UPDATE wdpr.wd_if_tran_data_error
   SET REPROCESS_FLAG = 'Y'
WHERE to_char(post_date,'DD-MON-YYYY')='&1';

dbms_output.put_line(CHR(10));
dbms_output.put_line('SQL Row Count=' || sql%rowcount);


COMMIT;

END;
/
EXIT;

