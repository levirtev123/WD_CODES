#!/bin/ksh
#----------------------------------------------------------
# Name: wd_FI006_sap_supplier.ksh
# Description: Update/Insert FI006 SAP Supplier Data into WD_SAP_SUPPLIER
# Usage: wd_FI006_sap_supplier.ksh Output_File_Path
#
#  Example:
#   Output_File_Path=...batch/log/wd_FI006_sap_supplier_log_<yyyymmddhh24miss>.txt
#
# Revision History:
#   2014-01-23 - Brian Stewart - prepared for V13
#   2018-04-25 - Brian Stewart - prepared for V16 - enhanced log displays
#
#----------------------------------------------------------

if [ $# -ne 1 ]; then
  echo "ERROR: Incorrect number of Parameters"
  echo "USAGE: $0 Output_File_Path"
  exit 1
else
  Output_File_Path=$1
fi

err=0

sqlplus -s $UP << EOF1 >>${Output_File_Path}

whenever sqlerror exit 1

set head off pages 0 lines 32676 feedb off tab off

SELECT DECODE(ckv.sap_supplier_check, 'OK', 'SAP_SUPPLIER=' || ckv.sap_supplier, ckv.sap_supplier_check) sap_supplier_check
      ,DECODE(ckv.sap_sup_name_check, 'OK', NULL, ckv.sap_sup_name_check) sap_sup_name_check
      ,DECODE(ckv.dup_row_check, 'OK', NULL, ckv.dup_row_check) dup_row_check
  FROM (SELECT etv1.sap_supplier sap_supplier
              ,DECODE(etv1.sap_supplier, NULL, 'ERROR: SAP_SUPPLIER CANNOT BE NULL', 'OK') sap_supplier_check
			  ,etv1.sap_sup_name sap_sup_name
			  ,DECODE(etv1.sap_sup_name, NULL, 'ERROR: SAP_SUP_NAME CANNOT BE NULL', 'OK') sap_sup_name_check
			  ,etv2.sap_sup_house_no || ' ' || etv2.sap_sup_street sap_sup_address
			  ,etv2.sap_sup_city sap_sup_city
			  ,etv2.sap_sup_state sap_sup_state
			  ,etv2.sap_sup_postal_code sap_sup_postal_code
			  ,DECODE(etv3.row_count, 1, 'OK', NULL, 'N/A', 'ERROR: DUPLICATE VENDOR ROWS') dup_row_check
		  FROM (SELECT REGEXP_REPLACE(TRIM(et.rec_type), '[^ -~]', '') rec_type
                      ,REGEXP_REPLACE(TRIM(SUBSTR(et.details, 1, 3)), '[^ -~]', '') function_code
                      ,REGEXP_REPLACE(TRIM(SUBSTR(et.details, 4, 10)), '[^ -~]', '') sap_supplier
                      ,REGEXP_REPLACE(TRIM(SUBSTR(et.details, 107, 35)), '[^ -~]', '') sap_sup_name
                  FROM wd_FI006_sap_supplier_ext_tab et
                 WHERE et.rec_type = 'VENDOR') etv1
              ,(SELECT REGEXP_REPLACE(TRIM(SUBSTR(et.details, 300, 10)), '[^ -~]', '') sap_sup_house_no
                      ,REGEXP_REPLACE(TRIM(SUBSTR(et.details, 240, 60)), '[^ -~]', '') sap_sup_street
                      ,REGEXP_REPLACE(TRIM(SUBSTR(et.details, 82, 40)), '[^ -~]', '') sap_sup_city
                      ,REGEXP_REPLACE(TRIM(SUBSTR(et.details, 368, 3)), '[^ -~]', '') sap_sup_state
                      ,REGEXP_REPLACE(TRIM(SUBSTR(et.details, 162, 10)), '[^ -~]', '') sap_sup_postal_code
                  FROM wd_FI006_sap_supplier_ext_tab et
                 WHERE et.rec_type = 'ADDRES') etv2
              ,(SELECT REGEXP_REPLACE(TRIM(et.rec_type), '[^ -~]', '') rec_type
                      ,COUNT(*) row_count
                  FROM wd_FI006_sap_supplier_ext_tab et
                 WHERE rec_type = 'VENDOR'
              GROUP BY rec_type) etv3
         WHERE etv1.function_code IN ('005','009')
           AND ROWNUM = 1
		) ckv
 WHERE ckv.sap_supplier_check != 'OK'
    OR ckv.sap_sup_name_check != 'OK'
    OR ckv.dup_row_check != 'OK'
;

EOF1

err=$?
if [ $err -ne 0 ]; then
    echo ===================================================================== >> ${Output_File_Path}
    echo "ERROR: CHECK SQL FAILED - error code = $err" >> ${Output_File_Path}
    echo ===================================================================== >> ${Output_File_Path}
    return $err
fi

sqlplus -s $UP << EOF2 >>${Output_File_Path}

whenever sqlerror exit 1

set echo off feedback off verify off termout off lines 1000 pages 0 serveroutput on

DECLARE

BEGIN

MERGE INTO wd_sap_supplier dest
USING (
SELECT ckv.sap_supplier
      ,ckv.sap_sup_name
      ,ckv.sap_sup_address
      ,ckv.sap_sup_city
      ,ckv.sap_sup_state
      ,ckv.sap_sup_postal_code
  FROM (SELECT etv1.sap_supplier sap_supplier
              ,DECODE(etv1.sap_supplier, NULL, 'ERROR: SAP_SUPPLIER CANNOT BE NULL', 'OK') sap_supplier_check
			  ,etv1.sap_sup_name sap_sup_name
			  ,DECODE(etv1.sap_sup_name, NULL, 'ERROR: SAP_SUP_NAME CANNOT BE NULL', 'OK') sap_sup_name_check
			  ,etv2.sap_sup_house_no || ' ' || etv2.sap_sup_street sap_sup_address
			  ,etv2.sap_sup_city sap_sup_city
			  ,etv2.sap_sup_state sap_sup_state
			  ,etv2.sap_sup_postal_code sap_sup_postal_code
			  ,DECODE(etv3.row_count, 1, 'OK', NULL, 'N/A', 'ERROR: DUPLICATE VENDOR ROWS') dup_row_check
		  FROM (SELECT REGEXP_REPLACE(TRIM(et.rec_type), '[^ -~]', '') rec_type
                      ,REGEXP_REPLACE(TRIM(SUBSTR(et.details, 1, 3)), '[^ -~]', '') function_code
                      ,REGEXP_REPLACE(TRIM(SUBSTR(et.details, 4, 10)), '[^ -~]', '') sap_supplier
                      ,REGEXP_REPLACE(TRIM(SUBSTR(et.details, 107, 35)), '[^ -~]', '') sap_sup_name
                  FROM wd_FI006_sap_supplier_ext_tab et
                 WHERE et.rec_type = 'VENDOR') etv1
              ,(SELECT REGEXP_REPLACE(TRIM(SUBSTR(et.details, 300, 10)), '[^ -~]', '') sap_sup_house_no
                      ,REGEXP_REPLACE(TRIM(SUBSTR(et.details, 240, 60)), '[^ -~]', '') sap_sup_street
                      ,REGEXP_REPLACE(TRIM(SUBSTR(et.details, 82, 40)), '[^ -~]', '') sap_sup_city
                      ,REGEXP_REPLACE(TRIM(SUBSTR(et.details, 368, 3)), '[^ -~]', '') sap_sup_state
                      ,REGEXP_REPLACE(TRIM(SUBSTR(et.details, 162, 10)), '[^ -~]', '') sap_sup_postal_code
                  FROM wd_FI006_sap_supplier_ext_tab et
                 WHERE et.rec_type = 'ADDRES') etv2
              ,(SELECT REGEXP_REPLACE(TRIM(et.rec_type), '[^ -~]', '') rec_type
                      ,COUNT(*) row_count
                  FROM wd_FI006_sap_supplier_ext_tab et
                 WHERE rec_type = 'VENDOR'
              GROUP BY rec_type) etv3
         WHERE etv1.function_code IN ('005','009')
           AND ROWNUM = 1
		) ckv
 WHERE ckv.sap_supplier_check = 'OK'
   AND ckv.sap_sup_name_check = 'OK'
   AND ckv.dup_row_check = 'OK'
) src
   ON (dest.wd_sap_supplier = src.sap_supplier)
WHEN MATCHED THEN 
   UPDATE SET dest.wd_sap_sup_name        = src.sap_sup_name
             ,dest.wd_sap_sup_address     = src.sap_sup_address
             ,dest.wd_sap_sup_city        = src.sap_sup_city
             ,dest.wd_sap_sup_state       = src.sap_sup_state
             ,dest.wd_sap_sup_postal_code = src.sap_sup_postal_code
WHEN NOT MATCHED THEN
   INSERT (dest.wd_sap_supplier
          ,dest.wd_sap_sup_name
          ,dest.wd_sap_sup_address
          ,dest.wd_sap_sup_city
          ,dest.wd_sap_sup_state
          ,dest.wd_sap_sup_postal_code)
   VALUES (src.sap_supplier
          ,src.sap_sup_name
          ,src.sap_sup_address
          ,src.sap_sup_city
          ,src.sap_sup_state
          ,src.sap_sup_postal_code)
;

dbms_output.put_line(CHR(10));
dbms_output.put_line('WD_SAP_SUPPLIER Rows Updated=' || sql%rowcount);

COMMIT;

END;
/

EOF2

err=$?
if [ $err -ne 0 ]; then
    echo ===================================================================== >> ${Output_File_Path}
    echo "ERROR: MERGE SQL FAILED - error code = $err" >> ${Output_File_Path}
    echo ===================================================================== >> ${Output_File_Path}
    return $err
fi

chmod 775 ${Output_File_Path}

err=$?
if [ ${err} -ne 0 ]; then
  echo =====================================================================
  echo "ERROR: Chmod Output File FAILED - error code = ${err}"
  echo =====================================================================
  exit 1
fi

return $?