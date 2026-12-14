if [ $# -ne 1 ]; then
  echo "ERROR: Incorrect number of Parameters"
  exit 1
else
  FOR=$1
fi

cd /opt/apps/datastg/PROD/interfaces/inbound/archive/sales
#ls -lrt posu* | wc -l
echo "SPECIFIED =${FOR}"
pwd
#checkproc=`ls posupld*| wc -l`
#echo "$checkproc File(s) present in sales folder"
find . -name "${FOR}"
