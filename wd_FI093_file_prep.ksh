#----------------------------------------------------------
# Name: wd_FI093_file_prep.ksh
# Description: Fix CTLTRL Totals
# Parameters: FI093_File_Path, FTM_File_Path
# Output: FI093 File, FI093 FTM File
# Created By: Brian Stewart
# Revision History:
#
# 2019/03/06 R. Holtzman
#
# 1. Replace:  $MMUSER/$MMPASS@$ORACLE_SID 
#       with:  /@simbawdpr
# 2. 
#----------------------------------------------------------

#!/bin/ksh
# wd_FI093_file_prep.ksh

#main
if [ $# -ne 2 ]
then
    printf "Usage: ${0} FI093_File_Path FTM_File_Path\n"
    exit 1
fi

sqlplus -s ${UP} << EOF >$1

whenever sqlerror exit 1

set head off pages 0 lines 32676 feedb off tab off

SELECT rec_type
    || detail
  FROM wd_fi093_ext_tab
 WHERE rec_type = 'CTLHDR256'
UNION ALL
SELECT rec_type
    || detail
  FROM wd_fi093_ext_tab
 WHERE SUBSTR(rec_type,1,1) = 'J'
UNION ALL
SELECT RPAD(NVL('CTLTRL', ' '), 6)
	|| RPAD(NVL(jrecs.total, ' '), 10)
	|| RPAD(NVL(jhdrecs.total, ' '), 10)
	|| RPAD(NVL(debit.total, ' '), 21)
	|| RPAD(NVL('-', ' '), 1)
	|| RPAD(NVL(credit.total, ' '), 21)
	|| RPAD(NVL(' ', ' '), 126) ctltrl
  FROM (SELECT TO_CHAR(COUNT(*)) total FROM wd_fi093_ext_tab WHERE SUBSTR(rec_type,1,1) = 'J') jrecs
	  ,(SELECT TO_CHAR(COUNT(*)) total FROM wd_fi093_ext_tab WHERE SUBSTR(rec_type,1,6) = 'JHDREC') jhdrecs
      ,(SELECT TO_CHAR(SUM(TO_NUMBER(SUBSTR(et.detail
                                    ,INSTR(et.detail,'|',1,3)+1
                                    ,INSTR(et.detail,'|',1,4)-INSTR(et.detail,'|',1,3)-1))),'FM999999999999.009') total
          FROM wd_fi093_ext_tab et
         WHERE rec_type = 'JNLREC|40') debit
      ,(SELECT TO_CHAR(SUM(TO_NUMBER(SUBSTR(et.detail
                                    ,INSTR(et.detail,'|',1,3)+1
                                    ,INSTR(et.detail,'|',1,4)-INSTR(et.detail,'|',1,3)-1))),'FM999999999999.009') total
          FROM wd_fi093_ext_tab et
         WHERE rec_type = 'JNLREC|50') credit
;

COMMIT;

EOF

sqlplus -s ${UP} << EOF2 >$2

whenever sqlerror exit 1

set head off pages 0 lines 32676 feedb off tab off

SELECT '|SIMBA|FI093'
    || '|'  || jhddate.post_vdate
    || '||' || jrecs.total
    || '|-' || credit.total
    || '|'  || debit.total ftmrec
  FROM (SELECT TO_CHAR(TO_DATE(SUBSTR(et.detail
                                     ,INSTR(et.detail,'|',1,1)+1
                                     ,INSTR(et.detail,'|',1,2)-INSTR(et.detail,'|',1,1)-1)
					          ,'MMDDYYYY')
					  ,'YYYY-MM-DD') post_vdate
          FROM wd_fi093_ext_tab et
         WHERE rec_type = 'JHDREC|FB'
		   AND ROWNUM = 1) jhddate
	  ,(SELECT TO_CHAR(COUNT(*)) total FROM wd_fi093_ext_tab WHERE SUBSTR(rec_type,1,1) = 'J') jrecs
      ,(SELECT TO_CHAR(SUM(TO_NUMBER(SUBSTR(et.detail
                                    ,INSTR(et.detail,'|',1,3)+1
                                    ,INSTR(et.detail,'|',1,4)-INSTR(et.detail,'|',1,3)-1))),'FM999999999999.009') total
          FROM wd_fi093_ext_tab et
         WHERE rec_type = 'JNLREC|40') debit
      ,(SELECT TO_CHAR(SUM(TO_NUMBER(SUBSTR(et.detail
                                    ,INSTR(et.detail,'|',1,3)+1
                                    ,INSTR(et.detail,'|',1,4)-INSTR(et.detail,'|',1,3)-1))),'FM999999999999.009') total
          FROM wd_fi093_ext_tab et
         WHERE rec_type = 'JNLREC|50') credit
;

COMMIT;

EOF2

return $?
