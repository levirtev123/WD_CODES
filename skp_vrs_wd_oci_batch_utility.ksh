#!/bin/ksh
#----------------------------------------------------------
# Name: wd_oci_batch_utility.ksh
# Description: Call OCI Batch Web Service
# Usage: wd_oci_batch_utility.ksh URL Authorization_ID
#
#  Example:
#   URL=https://wdpr-<env>-mfcs-mcs.oracleindustry.com/bdi-process-flow/resources/batch/processes/operator/IINDBATCH_PROCESS_ADHOC?processParameters=callerId=DISNEYUC4,correlationId=1234
#   Authorization_ID=<authid>
#
# Revision History:
#   2018-04-03 - Brian Stewart - prepared for V16
#
#----------------------------------------------------------

if [ $# -ne 2 ]; then
  echo "ERROR: Incorrect number of Parameters"
  echo "USAGE: $0 URL Authorization_ID"
  exit 1
else
  URL=$1
  Authorization_ID=$2
fi

echo "URL=${URL}"
echo "Authorization_ID=${Authorization_ID}"

#Response=`curl -X POST "${URL}" -H "Authorization: Basic ${Authorization_ID}" -H "skipVersion"`
#Response=`curl -X POST "${URL}skipVersion" -H "Authorization: Basic ${Authorization_ID}" -H "Accept-Version:16.0"`
Response=`curl -X POST "${URL}&skipVersion" -H "Authorization: Basic ${Authorization_ID}"`

if [ $? != 0 ]
then
    echo =====================================================================
    echo "ERROR: OCI Batch Web Service Call FAILED"
    echo =====================================================================
    exit 1
else
    echo =====================================================================
    echo "OCI Batch Web Service Call Successful"
    echo "Response=${Response}"
    echo =====================================================================
fi

exit $?
