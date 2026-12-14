#!/bin/ksh
#----------------------------------------------------------
# Name: wd_gtms_pims_po_interface.ksh
# Description: Extract Orders for GTMS and PIMS
# 
# Revision History:
#
#----------------------------------------------------------

File_Name=$1
Export_Path=$2
echo "Output_File_Path=$Export_Path"
CUR_DATE=$(date +%Y%m%d%H%M%S)
UNDERSCORE="_"

sqlplus -s $UP << EOF > $Export_Path/$File_Name$UNDERSCORE$CUR_DATE.csv

whenever sqlerror exit 1

set head off pages 0 lines 32676 feedb off tab off

SELECT LOWER(FISCAL_WEEK) AS WEEK
       ,NVL(UIF.UDA_TEXT, NVL(BPH.UDA_TEXT, IM.ITEM)) AS SKU
       ,TRIM(FC.LOC) AS STORE
       ,SUM(ADJUSTED_SALES) AS ADJUSTED_SALES
FROM WD_RDF_ADJUSTED_SALES FC
    INNER JOIN ITEM_MASTER IM ON TRIM(FC.ITEM) = IM.ITEM
    INNER JOIN WD_FISCAL_CALENDAR FCR ON TRIM(FC.EOW_DATE) = FCR.FISCAL_DAY
    LEFT OUTER JOIN UDA_ITEM_FF UIF ON IM.ITEM = UIF.ITEM AND UIF.UDA_ID = 76301
    LEFT OUTER JOIN UDA_ITEM_FF BPH ON IM.ITEM = BPH.ITEM AND BPH.UDA_ID = 76341
GROUP BY FISCAL_WEEK
       ,NVL(UIF.UDA_TEXT, NVL(BPH.UDA_TEXT, IM.ITEM))
       ,FC.LOC
;

EOF

chmod 777 $Export_Path/$File_Name$UNDERSCORE$CUR_DATE.csv

exit $?


