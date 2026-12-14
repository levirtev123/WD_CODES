#!/bin/ksh
#----------------------------------------------------------
# Name: wd_email_utility.ksh
# Description: Email Utility with Parameters for From Mailbox, Subject, Address List, Body Text and Optional File Attachment(s)
# Usage: wd_email_utility.ksh From_Mailbox Subject Address_List_Path Body_Text_File_Path [Optional File_Attachment_Path]
#
#  Example:
#   From_Mailbox="<environment_mailbox>@<host_server_name>"
#   Subject="SIMBA <environment> Batch has finished at <hh24:mi:ss>"
#   Address_List_Path=.../batch/email/RMS_BATCH_DONE_email.txt
#   Body_Text_File_Path=.../batch/email/BLANK_BODY.txt
#   Optional File_Attachment_Path=".../interfaces/outbound/email/<sample_file>_<yyyymmddhh24miss>.csv"
#
# Revision History:
#   2014-01-23 - Brian Stewart - rewritten and enhanced for Linux and V13
#   2018-05-31 - Brian Stewart - prepared for V16 - replaced uuencode with -a for file attachments
#
#----------------------------------------------------------

if [ $# -lt 4 ] || [ $# -gt 5 ]; then
  echo =====================================================================
  echo "ERROR: Incorrect number of Parameters"
  echo "USAGE: $0 From_Mailbox Subject Address_List_Path Body_Text_File_Path [Optional File_Attachment_Path]"
  echo =====================================================================
  exit 1
else
  From_Mailbox=$1
  echo "From_Mailbox=${From_Mailbox}"
  Subject=$2
  echo "Subject=${Subject}"

  Address_List_Path=$3
  text_file_count=`find ${Address_List_Path} -type f -name "*.txt" 2>/dev/null | wc -l`
  if [ ${text_file_count} -eq 1 ]; then
    echo "Address_List_Path=${Address_List_Path}"
  else
    echo =====================================================================
    echo "ERROR: Address_List_Path ${Address_List_Path} is NOT a valid Single Text File Path"
    echo =====================================================================
    exit 1
  fi
  address_count=`grep "@" ${Address_List_Path} 2>/dev/null | wc -l`
  if [ ${address_count} -eq 0 ]; then
    echo =====================================================================
    echo "ERROR: Address_List_Path ${Address_List_Path} does NOT contain any Email Addresses"
    echo =====================================================================
    exit 1
  fi

  Body_Text_File_Path=$4
  text_file_count=`find ${Body_Text_File_Path} -type f -name "*.txt" 2>/dev/null | wc -l`
  if [ ${text_file_count} -eq 1 ]; then
    echo "Body_Text_File_Path=${Body_Text_File_Path}"
  else
    echo =====================================================================
    echo "ERROR: Body_Text_File_Path ${Body_Text_File_Path} is NOT a valid Single Text File Path"
    echo =====================================================================
    exit 1
  fi

  no_of_args=$#
  if [ ${no_of_args} -eq 4 ]; then
    File_Attachment_Path=
  else
    File_Attachment_Path=$5
    echo "File_Attachment_Path=${File_Attachment_Path}"
    file_count=`ls -1 ${File_Attachment_Path} 2>/dev/null | wc -l`
    if [ ${file_count} -eq 0 ]; then
      echo =====================================================================
      echo "WARNING: No Files Found for ${File_Attachment_Path}"
      echo =====================================================================
      no_of_args=3
    fi
  fi
fi

email_function()
{
  if [ ${no_of_args} -eq 4 ]; then
    echo "Sending Email with NO File Attachment(s)..."

    Email_Cmd="mailx -r '${From_Mailbox}' -s '${Subject}' -S smtp="smtp.wdprapps.disney.com"  ${Address_List}"
    echo "Email_Cmd=${Email_Cmd}"
    eval ${Email_Cmd} <${Body_Text_File_Path}

#    cat ${Body_Text_File_Path} | mailx -s "${Subject}" "${Address_List}" -- -f "${From_Mailbox}@`hostname --long`"

    if [ $? -ne 0 ]; then
      echo =====================================================================
      echo "ERROR: Email execution FAILED" 
      echo =====================================================================
      exit 1
    fi
  elif [ ${no_of_args} -eq 5 ]; then
    echo "Sending Email(s) with File Attachment(s)..."

    Email_Cmd="mailx -r '${From_Mailbox}' -s '${Subject}' "
    for File_Attachment in `ls -1 ${File_Attachment_Path}`
    do
      Email_Cmd="${Email_Cmd} -a '${File_Attachment}'"
    done
    Email_Cmd="${Email_Cmd} -S smtp="smtp.wdprapps.disney.com" ${Address_List}"
    echo "Email_Cmd=${Email_Cmd}"
    eval ${Email_Cmd} <${Body_Text_File_Path}

#    Email_Body="( cat ${Body_Text_File_Path}; "
#    for File_Attachment in `ls -1 ${File_Attachment_Path}`
#    do
#      echo "File_Attachment=${File_Attachment}"
#      Email_Body="${Email_Body} uuencode ${File_Attachment} `basename ${File_Attachment}`; "
#    done
#    Email_Body="${Email_Body} )"
#    eval ${Email_Body} | mailx -s "${Subject}" "${Address_List}" -- -f "${From_Mailbox}@`hostname --long`"

    if [ $? -ne 0 ]; then
      echo =====================================================================
      echo "ERROR: Email execution FAILED" 
      echo =====================================================================
      exit 1
    fi
  fi
}

Address_List=

echo "Building Email Address List from Address_List_Path as follows:"
for Email_Address in `cat ${Address_List_Path}`
do
  echo "${Email_Address}"
  if [[ ${Address_List} == "" ]]; then
    Address_List=${Email_Address}
  else
    Address_List="${Address_List} ${Email_Address}"
  fi
done

email_function ${Address_List}

if [ $? -ne 0 ]
then
  echo =====================================================================
  echo "ERROR: Email execution FAILED" 
  echo =====================================================================
  exit 1
else
  echo =====================================================================
  echo "Email execution SUCCESSFUL" 
  echo =====================================================================
fi

exit t
$?
