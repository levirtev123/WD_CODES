cd /opt/apps/datastg/LATEST/interfaces/inbound/sales
pwd
for file in *.txt;
do if [ ! -s $file ];
then echo $file;
fi;
done
for file in *.txt;
do if [ ! -s $file ];
then echo "Empty file(s) is present";
exit 1;
fi;
done
