
WHENEVER SQLERROR EXIT SQL.SQLCODE

SET echo OFF feedback ON verify ON termout ON lines 1000 pages 0 serveroutput ON

DECLARE

BEGIN

DELETE FROM ordhead_au
 WHERE modify_date < (SELECT vdate - &1 FROM period);

dbms_output.put_line(CHR(10));
dbms_output.put_line('ORDHEAD_AU Rows Deleted=' || sql%rowcount);

COMMIT;

DELETE FROM ordsku_au
 WHERE modify_date < (SELECT vdate - &1 FROM period);

dbms_output.put_line(CHR(10));
dbms_output.put_line('ORDSKU_AU Rows Deleted=' || sql%rowcount);

COMMIT;

DELETE FROM ordloc_au
 WHERE modify_date < (SELECT vdate - &1 FROM period);

dbms_output.put_line(CHR(10));
dbms_output.put_line('ORDLOC_AU Rows Deleted=' || sql%rowcount);

COMMIT;

END;
/
EXIT;
