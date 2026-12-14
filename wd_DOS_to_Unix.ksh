#!/bin/ksh
#----------------------------------------------------------
# Name: wd_DOS_to_Unix.ksh
# Description: Convert files with CRLF to LF
#
#----------------------------------------------------------

  Input_File_Path=$1
  Output_File_Path=$2
  Archive_Directory=$3

echo  "Input_File_Path=${Input_File_Path}"
echo  "Output_File_Path=${Output_File_Path}"
echo  "Archive_Directory=${Archive_Directory}"

tr -d '\r' < ${Input_File_Path} > ${Output_File_Path}

mv ${Input_File_Path} ${Archive_Directory}
#rm ${Input_File_Path}
chmod 777 ${Output_File_Path}
exit $?
