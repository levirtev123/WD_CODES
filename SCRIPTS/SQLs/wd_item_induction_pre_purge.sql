WHENEVER SQLERROR EXIT SQL.SQLCODE

SET echo OFF feedback ON verify ON termout ON lines 1000 pages 0 serveroutput ON

DECLARE

BEGIN

DELETE wdpr.wd_ic_item
 WHERE &1;

dbms_output.put_line(CHR(10));
dbms_output.put_line('wd_ic_item rows deleted=' || sql%rowcount);

DELETE wdpr.wd_ic_order
 WHERE &2;

dbms_output.put_line(CHR(10));
dbms_output.put_line('wd_ic_order rows deleted=' || sql%rowcount);

COMMIT;

END;
/
EXIT;