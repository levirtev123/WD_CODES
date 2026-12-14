#!/bin/ksh
#----------------------------------------------------------
# Name: wd_check_fts_simtlog_zip_files.ksh
# Description: Check in logs folder whether the file tranferred correctly or not to SIOCS FTS
# Usage:
#

if [ $# -ne 2 ]; then
  echo "ERROR: Incorrect number of Parameters"
  echo "USAGE: $1 Target_File_Path"
  echo "USAGE: $2 Source_File_Path"
  exit 1
fi

Target_File_Path="$1"
Source_File_Path="$2"

echo "Target_File_Path=${Target_File_Path}"
echo "Source_File_Path=${Source_File_Path}"

echo "SIMT Files present in the Source path:"

# Get the first matching SIMTLOG_*.zip file
SIM_FILE=$(find "${Source_File_Path}" -maxdepth 1 -type f -name "SIMTLOG_*.zip" | head -n 1)
echo " SIM FILE is $SIM_FILE "
# If no SIMTLOG file is found, exit
if [ -z "$SIM_FILE" ]; then
    echo "No SIMTLOG_*.zip file found."
    exit 1
fi

# Extract just the base filename
SIM_FILE_BASENAME=$(basename "$SIM_FILE")
echo " SIM FILE BASE NAME is $SIM_FILE_BASENAME"
# Search for matching .zip.log and .zip.p4.json-response files in target
MATCHING_FILES=$(find "${Target_File_Path}" -maxdepth 1 -type f \( -name "*$SIM_FILE_BASENAME*.log" -o -name "*$SIM_FILE_BASENAME*.p4.json-response" \))

# Count how many matching files were found
FILE_COUNT=$(echo "$MATCHING_FILES" | grep -c '^')
echo " File count is $FILE_COUNT"
# Decision logic
if [ "$FILE_COUNT" -eq 2 ]; then
    echo "Found exactly 2 files."
elif [ "$FILE_COUNT" -eq 1 ]; then
    echo "Only 1 file found. Exiting."
    exit 1
else
    echo "Found $FILE_COUNT files. No specific handling."
fi

