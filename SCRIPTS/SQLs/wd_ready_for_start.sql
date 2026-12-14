
WHENEVER SQLERROR EXIT SQL.SQLCODE

SET echo OFF feedback ON verify ON termout ON lines 1000 pages 0 serveroutput ON

DECLARE

BEGIN

UPDATE restart_program_status
   SET program_status = 'ready for start'
 WHERE restart_name IN &1;

dbms_output.put_line(CHR(10));
dbms_output.put_line('SQL Row Count=' || sql%rowcount);

COMMIT;

END;
/
EXIT;
