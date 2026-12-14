
WHENEVER SQLERROR EXIT SQL.SQLCODE

SET echo OFF feedback ON verify ON termout ON lines 1000 pages 0 serveroutput ON

DECLARE

BEGIN

UPDATE wd_code_detail cd
   SET code_desc = '&1'
      ,last_update_datetime = sysdate
      ,last_update_id = 'wd_update_ordupd_log_datetime'
 WHERE cd.code_type = 'SYSO'
   AND cd.code = 'ORDUPD';

dbms_output.put_line(CHR(10));
dbms_output.put_line('SQL Row Count=' || sql%rowcount);

COMMIT;

END;
/
EXIT;
