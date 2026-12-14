
WHENEVER SQLERROR EXIT SQL.SQLCODE

SET echo OFF feedback ON verify ON termout ON lines 1000 pages 0 serveroutput ON

DECLARE

BEGIN

DELETE FROM pos_mods
 WHERE last_update_datetime < (SELECT vdate - &1 FROM period);

dbms_output.put_line(CHR(10));
dbms_output.put_line('POS_MODS Rows Deleted=' || sql%rowcount);

COMMIT;

END;
/
EXIT;
