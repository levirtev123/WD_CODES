#! /bin/ksh
###-------------------------------------------------------------------------
###  File:  wd_create_fillrate.ksh
###
###  Desc:  UNIX shell script to run the embedded PL/SQL multi-threaded.
###         Each thread will create a single order.
### Revision History:
###    21-NOV-14  Replaced the following logic in accordance with Jay Corsetti"s email on how the fillrate/replenishment
###               sections work for induction.
###               *************************************************************************************************************************************
###               * NOTE:
###               *     ("If there is a value of Y for Fcstable then the following fields may hold values.  If the value is N, no values would be sent.
###               *        For WDW:
###               *            If Fcstable = Y then Item_Proj_Ind = Y and Activate_Date, FillRate_Cd_Val, Max_DaysUnits, Min_DaysUnits,
###               *                                                       Item_Shortage_Factor, Order_Control, Next_Review_dt, Review_Cycle_Cd,
###               *                                                       Cutoff_dt, Item_Outdate are sent
###               *            If Fcstable = N then Item_Proj_Ind = N and no other values sent
###               *
###               *        For SHDR:
###               *            Activate_Date, Order_Control, Review_Cycle_Cd, Min_Stock, Max_Stock, Min_Supply_Days, Max_Supply_Days, Stock_Cat,
###               *            Repl_Method, Time_Supply_Horizon, Incr_Pct, Non_Scaling_Ind, Max_Scale_Value, Day_of_Week, Use_Tolerance_Ind,
###               *            Service_Level_Type, Service_Level, Inv_Selling_Days, Lost_Sales_Factor, Pres_Stock, Add_Lead_Time_Ind"):
###               *************************************************************************************************************************************
###                   WHERE iri.repl_method IS NOT NULL
###               With:
###                   WHERE iri.fcstable = 'Y'
###               --kendl002
###    20-NOV-14  Replaced the following logic for Shanghai:
###                   WHERE iri.max_daysunits IS NOT NULL
###               With:
###                   WHERE iri.repl_method IS NOT NULL
###               --kendl002
###    20-NOV-14  Replaced:
###                   IF NOT WD_CREATE_ORDER_SQL.CREATE_FILL_RATE(L_error_message,
###               With:
###                   IF NOT WDPR.WD_CREATE_ORDER_SQL.CREATE_FILL_RATE(L_error_message,
###               --kendl002
###    23-OCT-14  Replaced:
###                   echo
###               With:
###                   echo -e
###                   -- This is a nuance to Linux.  The -e is used so that echo can properly represent backslash escapes
###                   -- characters like \n and \t otherwise those characters would be represented as literal characters
###               --kendl002
###      11-APR-12  Added:
###                   DEBUG_LOG="$MMHOME/log/wd_create_fillrate`date '+%Y%m%d'.log"
###                 Added:
###                   echo "  " >> ${DEBUG_LOG}
###                   echo "-- ==========================================================================" >> ${DEBUG_LOG}
###                   echo "Start ${0}: ${option}  `date`" >> ${DEBUG_LOG}
###                 Replaced:
###                   $ORACLE_HOME/bin/sqlplus -s $UP <<EOF >$DEPTS
###                 With:
###                   $ORACLE_HOME/bin/sqlplus -s $UP <<EOF >$DEPTS >>${DEBUG_LOG}
###                 Replaced:
###                   echo "$logdate Program: $PROGRAM: Started; Processing $NUMRECS orders" >> $LOG
###                 With:
###                   echo "$logdate Program: $PROGRAM: Started; Processing $NUMRECS orders" >> $LOG >> ${DEBUG_LOG}
###                 Replaced:
###                   echo "$logdate Program: $PROGRAM: Package call errors for PL/SQL block, dept $2  " >> $LOG
###                 With:
###                   echo "$logdate Program: $PROGRAM: Package call errors for PL/SQL block, dept $2  " >> $LOG >> ${DEBUG_LOG}
###                 Replaced:
###                   echo "$logdate Program: $prog: Terminated with errors for $PROGRAM dept $2  " >> $LOG
###                 With:
###                   echo "$logdate Program: $prog: Terminated with errors for $PROGRAM dept $2  " >> $LOG >> ${DEBUG_LOG}
###                 Replaced:
###                   (run_plsql_function ${dept}) || ( touch $failed && echo "Record ${dept} failed" );
###                 With:
###                   (run_plsql_function ${dept}) || ( touch $failed && echo "Record ${dept} failed" ) | tee -a ${DEBUG_LOG};
###                 Replaced:
###                   echo "$logdate Program: $PROGRAM: Completed with errors" >> $LOG
###                 With:
###                   echo "$logdate Program: $PROGRAM: Completed with errors" >> $LOG >> ${DEBUG_LOG}
###                 Replaced:
###                   echo "$logdate Program: $PROGRAM: Completed successfully" >> $LOG
###                 With:
###                   echo "$logdate Program: $PROGRAM: Completed successfully" >> $LOG >> ${DEBUG_LOG}
###                 Replaced:
###                   echo "$logdate Program: $PROGRAM: dept $2: Started"
###                 With:
###                   echo "$logdate Program: $PROGRAM: dept $2: Started" | tee -a ${DEBUG_LOG}
###      16-APR-12  Added:
###                   echo "$plsql_result" >> ${DEBUG_LOG}
###                 IM397061/C67384
###                 --kendl002
###-------------------------------------------------------------------------

# Initialize number of parallel threads
SLOTS=0
PROGRAM=`basename $0`
ERR=$MMHOME/error/err.${PROGRAM}.`date +'%b_%d'`
logfile=`date +%h_%d.log`
log_date=$(date +%h_%d.log)
logdate=`date +"%a %h %d %T"`
RUNDATE=`date +"%m%d%Y%H%M%S"`


#Log file...
#LOG=$MMHOME/log/${logfile}
LOG=$MMHOME/log/${log_date}
##DEBUG_LOG="$MMHOME/log/wd_create_fillrate_`date '+%Y%m%d'.log"
DEBUG_LOG="$MMHOME/log/wd_create_fillrate_$(date +%Y%m%d).log"
echo "DEBUG_LOG=${DEBUG_LOG}"
touch ${DEBUG_LOG}
chmod 777 ${DEBUG_LOG}

USAGE="Usage: $PROGRAM <connect> <# parallel threads> [run date]\n
<# parallel threads> is the number of basename $0 threads to run in parallel.\n
This is a required parameter, and does not use values on the RESTART_CONTROL table.\n
It must be an integer larger than 0.\n
[run date] is an optional parameter. It will default to the current system date.\n
If entered, it must use the format mmddyyyyhh24miss. The program searches for items\n
processed on the entered run date.\n
"

# Test for the number of input arguments
if [ $# -lt 2 ]
then
   echo Number of input parameters: $# | tee -a ${DEBUG_LOG}
   echo -e $USAGE | tee -a ${DEBUG_LOG}
   exit 1
fi

CONNECT=$1
SLOTS=$2
echo $UP

# Test for the number of threads
# If the user does not designate the number of parallel threads, then default to RESTART_CONTROL.NUM_THREADS
if [ $SLOTS -eq 0 -o $SLOTS -lt 1 ]
then
   echo Number of slots: $SLOTS | tee -a ${DEBUG_LOG}
   echo -e $USAGE | tee -a ${DEBUG_LOG}
   exit 1
fi

if [ $# -eq 3 ]
then
   RUNDATE=$3
else
   RUNDATE=`$ORACLE_HOME/bin/sqlplus -s $UP <<E_O_F
   set pause off
   set echo off
   set heading off
   set feedback off
   set verify off
   set pages 0
   select to_char(max(run_date), 'mmddyyyy')
     from wd_ic_item
/
E_O_F`
fi


echo "  " >> ${DEBUG_LOG}
echo "-- ==========================================================================" >> ${DEBUG_LOG}
echo "Start ${0}: ${option}  `date`" >> ${DEBUG_LOG}


# Set filename to contain this runs department list
DEPTS=${MMHOME}/log/${PROGRAM}.$$

# Set filename to flag any failed executions
failed=${MMHOME}/log/$PROGRAM.$$
[ -f $failed ] && rm $failed

# If this script is killed, cleanup
trap "kill -15 0; rm -f $failed -f $DEPTS; exit 15" 1 2 3 15

# Get the list of departments to be processed
[ -f $DEPTS ] && rm $DEPTS
$ORACLE_HOME/bin/sqlplus -s $UP <<EOF >$DEPTS
set pause off
set echo off
set heading off
set feedback off
set verify off
set linesize 500
set pages 0
col dept for 999999

           SELECT COUNT(*), dept
        FROM (SELECT TO_NUMBER(iri.com_dpt) dept
                FROM wd_ic_item iri
                JOIN item_master iem ON (iri.item = iem.item)
               WHERE iri.fcstable = 'Y'
                 AND iri.status_flag IS NOT NULL
                 AND iri.com_dpt IS NOT NULL)
    GROUP BY dept
    ORDER BY 1 desc;
EOF

# Check for any Oracle errors from the SQLPLUS process
[ `grep "^ORA-" $DEPTS | wc -l` -gt 0 ] && exit 1


run_plsql_function () {
#set -x

logdate=`date +"%a %h %d %T"`
echo "$logdate Program: $PROGRAM: dept $2: Started" | tee -a ${DEBUG_LOG}

COM_DPT="${2}"

plsql_result=`sqlplus -s $UP <<FINITO
      whenever sqlerror exit 1
      set serveroutput on size 500000
      set echo off
      set feedback off
      set termout off
      set verify off
      set pages 0
      set lines 5000
      VARIABLE outtext VARCHAR2(4000)

      DECLARE

         ERROR_EXIT                EXCEPTION;
         L_error_message           VARCHAR2(255);
         L_num_recs                NUMBER;
         L_com_dpt                 wd_ic_item.com_dpt%TYPE;
--         L_run_date                DATE := TO_DATE('$RUNDATE', 'mmddyyyyhh24miss');

      BEGIN

         L_com_dpt := '$COM_DPT';

         IF NOT WDPR.WD_CREATE_ORDER_SQL.CREATE_FILL_RATE(L_error_message,
                                                          L_com_dpt) THEN
            L_error_message := L_error_message || '; dept=' || L_com_dpt;
            RAISE ERROR_EXIT;
         END IF;

         :outtext := 'TRUE  ';
         COMMIT;

      EXCEPTION
         WHEN ERROR_EXIT THEN
            :outtext := 'FALSE ' || L_error_message;
            ROLLBACK;
         WHEN OTHERS THEN
            L_error_message := SQLERRM || ' wd_create_orders ' || TO_CHAR(SQLCODE);
            :outtext := 'FALSE ' || L_error_message;
            ROLLBACK;
      END;
      /
      print :outtext
      exit
   FINITO`

   len=`expr length "$plsql_result"`

   logdate=`date +"%a %h %d %T"`
   if [ `echo "$plsql_result" | grep 'ERROR' | wc -l` -eq 1 ]
   then
      echo "$logdate Program: $PROGRAM: Package call errors for PL/SQL block, dept $2  " >> $LOG >> ${DEBUG_LOG}
      err_msg=`expr substr "$plsql_result" 7 "$len"`
      echo "$logdate Program: $PROGRAM: $err_msg for dept $2 "  >> $ERR >> ${DEBUG_LOG}
      echo "$logdate Program: $PROGRAM: $err_msg for dept $2 "
      return 1
   else
      if [ `echo "$plsql_result" | grep 'FALSE' | wc -l` -eq 1 ]
      then
         echo "$logdate Program: $prog: Terminated with errors for $PROGRAM dept $2  " >> $LOG >> ${DEBUG_LOG}
         err_msg=`expr substr "$plsql_result" 7 "$len"`
         echo "$logdate Program: $PROGRAM: $err_msg for dept $2  "  >> $ERR >> ${DEBUG_LOG}
         echo "$logdate Program: $PROGRAM: $err_msg for dept $2  "
         return 1
      else
        # logdate=`date +"%a %h %d %T"`
logdate=$(date +"%a %h %d %T")
         echo "$plsql_result" >> ${DEBUG_LOG}
         echo "$logdate Program: $PROGRAM: Terminated OK for dept $2 " | tee -a ${DEBUG_LOG}
         return 0
      fi
   fi
}
#####  End of Function

NUMRECS=`wc -l $DEPTS`
echo "$logdate Program: $PROGRAM: Started; Processing $NUMRECS orders" >> $LOG >> ${DEBUG_LOG}
cat $DEPTS | awk 'BEGIN{printf("%8.8s%8.8s\n", "COUNT", "DEPT")}; {printf("%8.8s%8.8s\n", $1, $2)}' >> ${DEBUG_LOG}
echo "" >> ${DEBUG_LOG}

# Run the PL/SQL block in parallel each processing a department
cat $DEPTS | while read dept
do
   if [ `jobs | wc -l` -lt $SLOTS ]
   then
      (
      (run_plsql_function ${dept}) || ( touch $failed && echo "Record ${dept} failed" ) | tee -a ${DEBUG_LOG};
      ) &
   else
      # Loop until a thread becomes available
      while [ `jobs | wc -l` -ge $SLOTS ]
      do
         sleep 2
      done
      (
      (run_plsql_function ${dept}) || ( touch $failed && echo "Record ${dept} failed" ) | tee -a ${DEBUG_LOG};
      ) &
   fi
done

# Wait for all of the threads to complete
wait

# Remove the list of DEPARTMENTS file
rm $DEPTS

# Check for the existence of a failed file from any of the threads
# and determine exit status
if [ -f $failed ]
then
   echo "$logdate Program: $PROGRAM: Completed with errors" >> $LOG >> ${DEBUG_LOG}
   rm $failed
   exit 1
else
   echo "$logdate Program: $PROGRAM: Completed successfully" >> $LOG >> ${DEBUG_LOG}
   exit 0
fi

