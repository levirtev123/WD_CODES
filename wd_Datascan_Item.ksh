#!/bin/ksh
#----------------------------------------------------------
# Name: wd_Datascan_Item.ksh
# Description: Extract Item Data for Datascan Interface
# Usage: wd_Datascan_Item.ksh Output_File_Path
#
#  Example:
#   Output_File_Path=...interfaces/outbound/datascan/SIMBA_Datascan_Item_<yyyymmddhh24miss>.txt
#
# Revision History:
#
#   2013-05-17 - Brian Stewart - Renamed from wd_RGISitemlist.ksh and added Tran Level Item field and Pipe delimiters
#   2017-12-12 - Brian Stewart - Prepared for V16
#
#----------------------------------------------------------

if [ $# -ne 1 ]; then
  echo "ERROR: Incorrect number of Parameters"
  echo "USAGE: $0 Output_File_Path"
  exit 1
else
  Output_File_Path=$1
fi

echo "Output_File_Path=${Output_File_Path}"

sqlplus -s $UP << EOF >${Output_File_Path}

whenever sqlerror exit 1

set head off pages 0 lines 32676 feedb off tab off

 SELECT DISTINCT TRIM(TO_CHAR(im.item)) 
       || '|' 
       || TRIM(SUBSTR(im.short_desc, 1, 50))
       || '|' 
       || TRIM(TO_CHAR(im.item))
  FROM item_master im
      ,item_loc il
      ,store s
      ,wd_code_detail cd
      ,period p
 WHERE im.item_level = im.tran_level
   AND im.item_number_type IN ('UPC-A','EAN8','ISBN13','EAN13')
   AND il.item = im.item
   AND il.loc = s.store
   AND cd.code_type = 'DSCN'
   AND cd.code_desc = TO_CHAR(p.vdate, 'DD-MON-YY')
UNION
 SELECT DISTINCT TRIM(TO_CHAR(im2.item)) 
       || '|' 
       || TRIM(SUBSTR(im2.short_desc, 1, 50))
       || '|' 
       || TRIM(TO_CHAR(im2.item_parent))
  FROM item_master im1
      ,item_master im2
      ,item_loc il
      ,store s
      ,wd_code_detail cd
      ,period p
 WHERE im1.item_level = im1.tran_level
   AND im1.item_number_type IN ('UPC-A','EAN8','ISBN13','EAN13')
   AND im1.item = im2.item_parent
   AND im2.item_number_type IN ('UPC-A','EAN8','ISBN13','EAN13')
   AND il.item = im1.item
   AND il.loc = s.store
   AND cd.code_type = 'DSCN'
   AND cd.code_desc = TO_CHAR(p.vdate, 'DD-MON-YY')
;

EOF

totNbrRecs=$(wc -l  ${Output_File_Path} | awk '{print $1}')
echo "totNbrRecs=${totNbrRecs}"
if [ ${totNbrRecs} -gt 0 ]; then
  chmod 775 ${Output_File_Path}
else
  echo "Empty file - Removing ${Output_File_Path}"
  rm ${Output_File_Path}
fi

err=$?
if [ ${err} -ne 0 ]; then
  echo =====================================================================
  echo "ERROR: Chmod/Remove Output File FAILED - error code = ${err}"
  echo =====================================================================
  exit 1
fi

exit $?