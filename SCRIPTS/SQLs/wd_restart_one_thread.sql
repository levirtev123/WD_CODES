
WHENEVER SQLERROR EXIT SQL.SQLCODE

SET echo OFF feedback ON verify ON termout ON lines 1000 pages 0 serveroutput ON

DECLARE

BEGIN

UPDATE wdpr.restart_program_status
   SET RESTART_FLAG = 'Y'
 WHERE restart_name IN '&1' AND THREAD_VAL=&2;

dbms_output.put_line(CHR(10));
dbms_output.put_line('SQL Row Count=' || sql%rowcount);

delete from wdpr.restart_bookmark WHERE restart_name IN '&1' AND THREAD_VAL=&2;

dbms_output.put_line(CHR(10));
dbms_output.put_line('SQL Row Count=' || sql%rowcount);


COMMIT;

END;
/
EXIT;
