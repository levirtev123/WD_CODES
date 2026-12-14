#!/bin/ksh
#----------------------------------------------------------
# Name: wd_edocs.ksh
# Description: Generate EDOCS Files for Suppliers, SAP Suppliers, Supplier Attributes and Stores
# Usage: wd_edocs.ksh Edocs_ID Output_File_Path
#
#  Example:
#   Edocs_ID=EDOCS_SUPPLIER
#   Output_File_Path=.../interfaces/outbound/merch/SIMBA_EDOCS_SUPPLIER_<yyyymmddhh24miss>.txt
#
# Revision History:
#   2018-04-30 - Brian Stewart - prepared for V16
#
#----------------------------------------------------------

if [ $# -ne 2 ]; then
  echo "ERROR: Incorrect number of Parameters"
  echo "USAGE: $0 Edocs_ID Output_File_Path"
  exit 1
else
  Edocs_ID=$1
  Output_File_Path=$2
fi

echo "Edocs_ID=${Edocs_ID}"
echo "Output_File_Path=${Output_File_Path}"

err=0

case ${Edocs_ID} in
  EDOCS_SUPPLIER)
   `sqlplus -s $UP << EOF1 >>${Output_File_Path}
     
    whenever sqlerror exit 1

    set head off pages 0 lines 32676 feedb off tab off

    SELECT 'SUPPLIER' ||'|'||  
           'SUP_NAME'
      FROM dual
    UNION ALL  
    SELECT SUPPLIER ||'|'||  
           SUP_NAME
      FROM (SELECT to_char(supplier) SUPPLIER
                  ,sup_name SUP_NAME
              FROM sups
          ORDER BY supplier)
    ;`
    ;;
  EDOCS_SAP_SUPPLIER)
   `sqlplus -s $UP << EOF2 >>${Output_File_Path}
     
    whenever sqlerror exit 1

    set head off pages 0 lines 32676 feedb off tab off

    SELECT 'WD_SAP_SUPPLIER' ||'|'||  
           'WD_SAP_SUP_NAME'
      FROM dual
    UNION ALL  
    SELECT WD_SAP_SUPPLIER ||'|'||  
           WD_SAP_SUP_NAME
      FROM (SELECT wd_sap_supplier WD_SAP_SUPPLIER
                  ,wd_sap_sup_name WD_SAP_SUP_NAME
              FROM wd_sap_supplier
          ORDER BY wd_sap_supplier)
    ;`
    ;;
  EDOCS_SUP_ATTRIBUTES)
   `sqlplus -s $UP << EOF3 >>${Output_File_Path}
     
    whenever sqlerror exit 1

    set head off pages 0 lines 32676 feedb off tab off

    SELECT 'SUPPLIER' ||'|'||  
           'WD_SAP_SUPPLIER'
      FROM dual
    UNION ALL  
    SELECT SUPPLIER ||'|'||  
           WD_SAP_SUPPLIER
      FROM (SELECT to_char(supplier) SUPPLIER
                  ,wd_sap_supplier WD_SAP_SUPPLIER
              FROM wd_sup_attributes
             WHERE wd_sap_supplier IS NOT NULL
          ORDER BY supplier)
    ;`
    ;;
  EDOCS_STORE)
   `sqlplus -s $UP << EOF4 >>${Output_File_Path}
     
    whenever sqlerror exit 1

    set head off pages 0 lines 32676 feedb off tab off

    SELECT 'STORE' ||'|'||  
           'STORE_NAME'
      FROM dual
    UNION ALL  
    SELECT STORE ||'|'||  
           STORE_NAME
      FROM (SELECT to_char(store) STORE
                  ,store_name STORE_NAME
              FROM store
          ORDER BY store)
    ;`
    ;;
  *)
    echo =====================================================================
    echo "ERROR: Edocs_ID ${Edocs_ID} is not valid - Valid Values are EDOCS_SUPPLIER, EDOCS_SAP_SUPPLIER, EDOCS_SUP_ATTRIBUTES, EDOCS_STORE"
    echo "USAGE: $0 Edocs_ID Output_File_Path"
    echo =====================================================================
    exit 1
    ;;
esac

err=$?
if [ $err -ne 0 ]; then
  echo =====================================================================
  echo "ERROR: EDOCS SQL FAILED for EDOCS ID ${Edocs_ID} - error code = $err"
  echo =====================================================================
  exit 1
fi

chmod 775 ${Output_File_Path}

err=$?
if [ ${err} -ne 0 ]; then
  echo =====================================================================
  echo "ERROR: Chmod Output File FAILED - error code = ${err}"
  echo =====================================================================
  exit 1
fi

exit $?