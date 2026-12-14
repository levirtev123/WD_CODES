#----------------------------------------------------------
# Name: wd_export_abc_ind.ksh
# Description: Updates UDA8 with ABC code from RMS
#----------------------------------------------------------

#!/bin/ksh
PROGRAM=`basename $0`
logfile=`date +%h_%d.log`
logdate=`date +"%a %h %d %T"`
LOG=$MMHOME/log/${logfile}

USAGE="Usage: $PROGRAM <link>\n"

# Test for the number of input arguments
if [ $# -lt 1 ]
then
   echo Number of input parameters: $#
   echo $USAGE
   exit 1
fi

DLRWMSLINK=$1
WDWWMSLINK=$2

logdate=`date +"%a %h %d %T"`
echo "$logdate Program: $PROGRAM: Started" >> $LOG
echo "$logdate Program: $PROGRAM: Started"

echo "DLRWMSLINK =" $DLRWMSLINK
echo "WDWWMSLINK =" $WDWWMSLINK

#---------------------------------------------------------------------------------------
sqlplus -s $UP << EOF 
   whenever sqlerror exit 1
   set echo off feedback off verify off termout off pages 0
   set line 1000
   set serveroutput on

    UPDATE ITEM_MASTER@$WDWWMSLINK
    SET ITEM_MASTER_UDA8 = 'A'
    WHERE ITEM_ID IN (SELECT ITEM FROM UDA_ITEM_LOV WHERE UDA_ID = 203);

    COMMIT;
    
    INSERT INTO WD_KEY_ITEMS@$WDWWMSLINK (ITEM, KEY_CODE)
    SELECT fr.ITEM, fr.SERVICE_LEVEL_CODE
    FROM WD_FILL_RATE fr
    WHERE fr.ITEM NOT IN (SELECT ITEM FROM UDA_ITEM_LOV WHERE UDA_ID = 203)
        AND fr.LOC = 201
        AND fr.SERVICE_LEVEL_CODE IS NOT NULL; 
    COMMIT;    

    UPDATE ITEM_MASTER@$WDWWMSLINK im
    SET ITEM_MASTER_UDA8 = 'A'
    WHERE im.ITEM_ID IN (SELECT ITEM FROM WD_KEY_ITEMS@$WDWWMSLINK WHERE KEY_CODE = 'A');
          
    COMMIT;
    
    UPDATE ITEM_MASTER@$WDWWMSLINK im
    SET ITEM_MASTER_UDA8 = 'B'
    WHERE im.ITEM_ID IN (SELECT ITEM FROM WD_KEY_ITEMS@$WDWWMSLINK WHERE KEY_CODE = 'B');
    
    COMMIT;
    
    UPDATE ITEM_MASTER@$WDWWMSLINK im
    SET ITEM_MASTER_UDA8 = 'C'
    WHERE im.ITEM_ID IN (SELECT ITEM FROM WD_KEY_ITEMS@$WDWWMSLINK WHERE KEY_CODE = 'C');
    
    COMMIT;
    
    UPDATE ITEM_MASTER@$WDWWMSLINK im
    SET ITEM_MASTER_UDA8 = 'N'
    WHERE im.ITEM_ID IN (SELECT ITEM FROM WD_KEY_ITEMS@$WDWWMSLINK WHERE KEY_CODE = 'N');
    
    COMMIT;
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
