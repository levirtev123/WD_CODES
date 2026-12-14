#!/bin/ksh
#----------------------------------------------------------
# Name: wd_FI093_file_check.sh
# Description: Check FI093 for Large Files, Split and Prepare CTLTRL Totals
# Parameters: FI093 Directory, Byte Limit, Work Directory, External Table File Path, Archive Directory
# Output: Large FI093 Files Split and Prepared with CTLTRL Totals
# Created By: Brian Stewart
# Revision History:
#
# 2019/03/07  R. Holtzman
#
# Add:   
# Comment	Assumption that FI093 Interface has created 1 FI093 file in outbound/sap folder and corresponding FTM in outbound/sap/ftm 
# Comment	Requirement that this job must move existent FI093 file, if large, and corresponding FTM file, to archive
# 
# Fully qualified  /opt/apps/WDPRApps/batch/wdpr/scripts/wd_FI093_file_split.sh , not sourced 
# Fully qualified  /opt/apps/WDPRApps/batch/wdpr/scripts/wd_FI093_file_prep.sh , not sourced  
#  
#----------------------------------------------------------

#main
echo Executing wd_FI093_file_check.sh
if [ $# -ne 5 ]
then
    printf "Usage: ${0} FI093_Directory, Byte_Limit, Work_Directory, External_Table_File_Path, Archive Directory\n"
    exit 1
fi

FI093DIR=$1
BYTELIMIT=$2
WORKDIR=$3
EXTTABFILEPATH=$4
ARCHDIR=$5

fCount=`ls -1 ${FI093DIR} 2>/dev/null | egrep "^post_journal93_*" | wc -l`

if [ ${fCount} -eq 0 ]; then
   echo No FI093 files to process in ${FI093DIR}
   exit 0
else 
   echo Found ${fCount} files to process in ${FI093DIR}
fi

err=0

## loop thru files found in FI093 Directory

for FI093_file in `ls -1 ${FI093DIR} 2>/dev/null | egrep "^post_journal93_*"`
do
   echo Checking Original  ${FI093DIR}/${FI093_file} with File Size ${fSize} Bytes

   fSize=`wc -c ${FI093DIR}/${FI093_file} | awk '{print $1}'`

   if [ ${fSize} -gt ${BYTELIMIT} ]; then
      echo LARGE FILE FOUND - ${FI093DIR}/${FI093_file} Exceeds Byte Limit of ${BYTELIMIT} Bytes
      FI093_original_file=${FI093_file}     
      echo $FI093_original_file will be renamed and archived as part of Cleanup 
      echo
      echo Executing wd_FI093_file_split.sh
      /opt/apps/WDPRApps/batch/wdpr/scripts/wd_FI093_file_split.sh ${FI093DIR} ${FI093_file} ${EXTTABFILEPATH} ${WORKDIR} ${ARCHDIR}
      err=$?
      if [ $err -ne 0 ]; then
         echo =====================================================================
	 echo wd_FI093_file_split.sh failed - error code = $err
	 echo =====================================================================
	 exit 1
      else 
         echo =====================================================================
         echo wd_FI093_file_split.sh completed successfully
         echo =====================================================================
      fi
   else
	echo =====================================================================
        echo File size is less than Byte limit wd_FI093_file_split.sh not needed 
        echo =====================================================================
	exit 0
   fi 

   ## check to see if any Split Files created in Work Directory to Prep
   ## Note that Prep will
   ##   1) copy each Split File from Work to EXTTABFILEPATH/FI093_EXT_TAB_NAME 
   ##   Process each Split File: 
   ##     2) append 1 CTLTRL record at end of  EXTTABFILEPATH/FI093_EXT_TAB_NAME and save/write as $FI093DIR/${FI093_file} 
   ##     3) write 1  SIMBA|FI093 record   and save/write as $FI093DIR/ftm/$FI093_file} 

   wCount=`ls -1 ${WORKDIR} 2>/dev/null | egrep "^post_journal93_*" | wc -l`

   if [ ${wCount} -gt 0 ]; then
      echo
      echo Executing wd_FI093_file_prep.sh for ${wCount} Split files found in ${WORKDIR}
      /opt/apps/WDPRApps/batch/wdpr/scripts/wd_FI093_file_prep.sh ${WORKDIR} ${EXTTABFILEPATH} ${FI093DIR} ${ARCHDIR}
      err=$?
      if [ $err -ne 0 ]; then
	echo =====================================================================
	echo wd_FI093_file_prep.sh failed - error code = $err
	echo =====================================================================
	exit 1
      else
	echo =====================================================================
	echo wd_FI093_file_prep.sh completed successfully
	echo =====================================================================
      fi
   else
      echo
      echo Will not execute wd_FI093_file_prep.sh -  ${wCount} Split files found in ${WORKDIR}
   fi


   echo Cleanup 1 - Deleting FI093 Split files from $WORKDIR

   ## Note -  FI093 Split files on $WORKDIR are no longer current,  they have been updated and saved/written to $FI093DIR/${FI093_file}

   for FI093_file in `ls -1 ${WORKDIR} 2>/dev/null | egrep "^post_journal93_*"`
    do
      echo Deleting  ${WORKDIR}/${FI093_file}

      rm ${WORKDIR}/${FI093_file}
      err=$?
      if [ $err -ne 0 ]; then
	echo =====================================================================
	echo Delete ${WORKDIR}/${FI093_file} failed - error code = $err
	echo =====================================================================
	exit 1
     else
        echo =====================================================================
        echo Delete ${WORKDIR}/${FI093_file} successful 
        echo =====================================================================
     fi
    done
 
   echo Cleanup 2 - Copying $WORKDIR/wd_FI093_file_split_control  to $FI093DIR

   cp $WORKDIR/wd_FI093_file_split_control.`date +"%Y%m%d"`*  $FI093DIR
   err=$?
   if [ $err -ne 0 ]; then
      echo =====================================================================
      echo Copy wd_FI093_file_split_control failed - error code = $err
      echo =====================================================================
      exit 1
   else
      echo =====================================================================
      echo Copy wd_FI093_file_split_control to $FI093DIR completed successfully
      echo =====================================================================
   fi

   echo Cleanup 2 - Deleting ${WORKDIR}/wd_FI093_file_split_control 

   rm ${WORKDIR}/wd_FI093_file_split_control.`date +"%Y%m%d"`*
   err=$?
   if [ $err -ne 0 ]; then
      echo =====================================================================
      echo Delete ${WORKDIR}/wd_FI093_file_split_control failed - error code = $err
      echo =====================================================================
     exit 1
   else
      echo =====================================================================
      echo Delete ${WORKDIR}/wd_FI093_file_split_control successful
      echo =====================================================================
   fi

   echo Cleanup 2 - Moving ${FI093DIR}/wd_FI093_file_split_control  to $ARCHDIR

   mv ${FI093DIR}/wd_FI093_file_split_control.`date +"%Y%m%d"`* $ARCHDIR

   echo Cleanup 3 - Rename Original FI093 Large File ${FI093_original_file} to ${FI093_original_file}'_'TOOBIG

   mv ${FI093DIR}/$FI093_original_file  ${FI093DIR}/$FI093_original_file'_'TOOBIG

   echo Cleanup 3 - Moving ${FI093DIR}/$FI093_original_file'_'TOOBIG  to $ARCHDIR 

   mv ${FI093DIR}/$FI093_original_file'_'TOOBIG  $ARCHDIR

   ls -la $FI093DIR 

   echo Cleanup 3 - Rename FTM for Original FI093 Large File $FI093DIR/ftm/${FI093_original_file} to ${FI093_original_file}'_'TOOBIGFTM

   mv  $FI093DIR/ftm/${FI093_original_file}  $FI093DIR/ftm/${FI093_original_file}'_'TOOBIGFTM

   echo Cleanup 3 - Moving ${FI093DIR}/ftm/$FI093_original_file'_'TOOBIGFTM  to $ARCHDIR/ftm

   mv ${FI093DIR}/ftm/$FI093_original_file'_'TOOBIGFTM  $ARCHDIR/ftm

   ls -la $FI093DIR/ftm

done


echo wd_FI093_file_check.sh Completed Successfully
exit $err

