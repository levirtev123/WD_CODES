#Description: Update Custom Flex Attribute (CFS) date to prevent
# POS publishing of items that are not necessary
# Parameters: Connection
# Created By: Jay Gorrell
# Revision History:
#    2021-11-14 - Jay Gorrell - Initially wrote
#----------------------------------------------------------

#!/bin/ksh
# wd_uds_sync.ksh

PROGRAM=`basename "$0" .ksh`
logfile=`date +%Y%m%d.log`
logdate=`date +"%a %h %d %T"`
LOG=$MMHOME/log/${PROGRAM}_${logfile}

logdate=`date +"%a %h %d %T"`
echo "$logdate Program: $PROGRAM: Started" >> $LOG
echo "$logdate Program: $PROGRAM: Started"


#---------------------------------------------------------------------------------------
sqlplus -s $UP << EOF >>${LOG}
   whenever sqlerror exit 1
   set echo off feedback off verify off termout off pages 0
   set line 1000
   set serveroutput on

DECLARE

  L_NUMBER_OF_UPDATES  NUMBER :=0;

BEGIN

  SELECT COUNT(item) into L_NUMBER_OF_UPDATES
    from (
       SELECT *
       FROM wd_item_loc_cfa_ext_au
       WHERE     update_date > to_date('01-JAN-1900')
       AND (    NVL (new_number_11, -1) = NVL (old_number_11, -1)
            AND NVL (new_number_12, -1) = NVL (old_number_12, -1)
            AND NVL (new_number_13, -1) = NVL (old_number_13, -1)
            AND NVL (new_number_14, -1) = NVL (old_number_14, -1)
            AND NVL (new_number_15, -1) = NVL (old_number_15, -1)
            AND NVL (new_number_16, -1) = NVL (old_number_16, -1)
            AND NVL (new_number_17, -1) = NVL (old_number_17, -1)
            AND NVL (new_number_18, -1) = NVL (old_number_18, -1)
            AND NVL (new_number_19, -1) = NVL (old_number_19, -1)
            AND NVL (new_number_20, -1) = NVL (old_number_20, -1)
            AND NVL (new_varchar2_1, '-1') = NVL (old_varchar2_1, '-1')
            AND NVL (new_varchar2_2, '-1') = NVL (old_varchar2_2, '-1')
            AND NVL (new_varchar2_3, '-1') = NVL (old_varchar2_3, '-1')
            AND NVL (new_varchar2_4, '-1') = NVL (old_varchar2_4, '-1')
            AND NVL (new_varchar2_5, '-1') = NVL (old_varchar2_5, '-1')
            AND NVL (new_varchar2_6, '-1') = NVL (old_varchar2_6, '-1')
            AND NVL (new_varchar2_7, '-1') = NVL (old_varchar2_7, '-1')
            AND NVL (new_varchar2_8, '-1') = NVL (old_varchar2_8, '-1')
            AND NVL (new_varchar2_9, '-1') = NVL (old_varchar2_9, '-1')
            AND NVL (new_varchar2_10, '-1') = NVL (old_varchar2_10, '-1'))
);

  DBMS_OUTPUT.put_line('Number of CFA audit records to update ' || L_NUMBER_OF_UPDATES);

UPDATE wdpr.wd_item_loc_cfa_ext_au c
   SET update_date = '01-JAN-1900'
	 WHERE  update_date > to_date('01-JAN-1900')
       AND (    NVL (new_number_11, -1) = NVL (old_number_11, -1)
            AND NVL (new_number_12, -1) = NVL (old_number_12, -1)
            AND NVL (new_number_13, -1) = NVL (old_number_13, -1)
            AND NVL (new_number_14, -1) = NVL (old_number_14, -1)
            AND NVL (new_number_15, -1) = NVL (old_number_15, -1)
            AND NVL (new_number_16, -1) = NVL (old_number_16, -1)
            AND NVL (new_number_17, -1) = NVL (old_number_17, -1)
            AND NVL (new_number_18, -1) = NVL (old_number_18, -1)
            AND NVL (new_number_19, -1) = NVL (old_number_19, -1)
            AND NVL (new_number_20, -1) = NVL (old_number_20, -1)
            AND NVL (new_varchar2_1, '-1') = NVL (old_varchar2_1, '-1')
            AND NVL (new_varchar2_2, '-1') = NVL (old_varchar2_2, '-1')
            AND NVL (new_varchar2_3, '-1') = NVL (old_varchar2_3, '-1')
            AND NVL (new_varchar2_4, '-1') = NVL (old_varchar2_4, '-1')
            AND NVL (new_varchar2_5, '-1') = NVL (old_varchar2_5, '-1')
            AND NVL (new_varchar2_6, '-1') = NVL (old_varchar2_6, '-1')
            AND NVL (new_varchar2_7, '-1') = NVL (old_varchar2_7, '-1')
            AND NVL (new_varchar2_8, '-1') = NVL (old_varchar2_8, '-1')
            AND NVL (new_varchar2_9, '-1') = NVL (old_varchar2_9, '-1')
            AND NVL (new_varchar2_10, '-1') = NVL (old_varchar2_10, '-1'));

commit;

END;
/
quit
EOF

err=$?
logdate=`date +"%a %h %d %T"`
if  [[ $err -ne 0 ]]
then
    echo "$logdate Program: $PROGRAM: Script Failed" >> $LOG
        echo "$logdate Program: $PROGRAM: Script Failed"
    echo $err
else
     echo "$logdate Program: $PROGRAM: Terminated OK" >> $LOG
         echo "$logdate Program: $PROGRAM: Terminated OK"
fi

exit $err
