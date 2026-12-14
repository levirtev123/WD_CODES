#!/bin/ksh

#SQL Loader to load the W2W transfers that are in Approved status for Chain 3
# Created By: ARASG001
# -----------------------------------------------

echo "SQL Loader Initiate"
sleep 1m;

APPL_HOME=$SCRIPTS_HOME
export APPL_TOP_RMS_INB=$MMIN/receiving
date_stamp=`date +%Y%m%d.%H%M%S`
userpass=${UP}
run_pgm=`basename $0 .ksh`
filename=$APPL_TOP_RMS_INB/report.csv
ldrctrl_file=$APPL_HOME/wd_chain3_receipt_report.ctl
ldrlog=$MMLOG/wd_chain3_receiving.$date_stamp".log"
ldr_discardfile=$MMERR/wd_chain3_receiving.$date_stamp".discard"
ldr_badfile=$MMERR/wd_chain3_receiving.$date_stamp".bad"
LOAD_MULTI_FILE()
{

   curr_dir=$(pwd)
   dir_of_input=$(dirname "${filename}")
    curr_dir=$(pwd)
   dir_of_input=$(dirname "${filename}")
   file_template=$(basename "${filename}")
   echo "Changing to directory " "${dir_of_input}"
    cd "${dir_of_input}"
   pwd
   for each_file in "${file_template}"*
   do
      echo "Loading file: " "${each_file}"
      sqlldr userid=${userpass} \
             control=${ldrctrl_file} \
             data="${each_file}" \
             log="${ldrlog}_${each_file}" \
             discard=${ldr_discardfile} \
             bad=${ldr_badfile}
   done
   cd ${curr_dir}

}

LOAD_MULTI_FILE | tee -a ${ldrlog}

echo "WD_CHAIN3_RECEIVING_REPORT " $1 " load into wd_chain3_receiving_report completed"
if [ $? -ne 0 ]; then
  echo "SQL*Loader failed. Check the log file."
  exit 1
fi
