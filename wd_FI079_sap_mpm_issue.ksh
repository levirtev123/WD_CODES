#!/bin/ksh
#----------------------------------------------------------
# Name: wd_FI079_sap_mpm_issue.ksh
# Description: Prepare FI079 SAP MPM Issue file for Valid SAP MPM Update
# Usage: wd_FI079_sap_mpm_issue.ksh Output_File_Path
#
#  Example:
#   Output_File_Path=...interfaces/inbound/sap/work/wd_FI079_sap_mpm_issue_<yyyymmddhh24miss>.<random_number>.txt
#
# Revision History:
#   2014-01-23 - Brian Stewart - prepared for V13
#   2018-05-02 - Brian Stewart - prepared for V16 - changed code_detail to wd_code_detail, replaced hardcoded 'TY_" with code_type SAP3 to select Product Type values, added group by of Product Type values
#
#----------------------------------------------------------

if [ $# -ne 1 ]; then
  echo "ERROR: Incorrect number of Parameters"
  echo "USAGE: $0 Output_File_Path"
  exit 1
fi

fCheck=`ls -1 ${1} 2>/dev/null | wc -l`

if [ ${fCheck} -ne 0 ]; then
  rm ${1}
fi

Output_File_Path=$1.$RANDOM.txt
echo "Output_File_Path=${Output_File_Path}"

sqlplus -s $UP << EOF1 >${Output_File_Path}

whenever sqlerror exit 1

set head off pages 0 lines 32676 feedb off tab off

SELECT           'SAP_MPM_TYPE'
       || '|' || 'SAP_MPM_VALUE'
       || '|' || 'SAP_MPM_DESC'
       || '|' || 'SAP_MPM_ROYALTY_IND'
  FROM dual
 WHERE (SELECT COUNT(*)
          FROM (SELECT REGEXP_REPLACE(LTRIM(TRIM(SUBSTR(et.details, 1, 18)), 0), '[^ -~]', '') sap_material
                      ,REGEXP_REPLACE(REGEXP_REPLACE(TRIM(SUBSTR(et.details, 23, 40)), '[^ -~]', ''), ',', ' ') sap_material_desc
                      ,REGEXP_REPLACE(TRIM(SUBSTR(et.details, 279, 4)), '[^ -~]', '') sap_product_type
                      ,REGEXP_REPLACE(TRIM(SUBSTR(et.details, 283, 1)), '[^ -~]', '') sap_dubbed_royalty_ind
                      ,REGEXP_REPLACE(TRIM(SUBSTR(et.details, 635, 4)), '[^ -~]', '') sap_style_code
                  FROM wd_FI079_sap_mpm_issue_ext_tab et) etv1
              ,(SELECT SUBSTR(wvsm.sap_mpm_value, 4, 4) sap_product_type
                  FROM wd_valid_sap_mpm wvsm
                 WHERE wvsm.sap_mpm_type = 'M'
                   AND SUBSTR(wvsm.sap_mpm_value, 1, 3) IN (SELECT code FROM wd_code_detail WHERE code_type = 'SAP3')
              GROUP BY SUBSTR(wvsm.sap_mpm_value, 4, 4)) wvsmv
              ,(SELECT cd.code sap_style_code
                  FROM wd_code_detail cd
                 WHERE cd.code_type = 'SAP2') cdv
         WHERE etv1.sap_product_type = wvsmv.sap_product_type
           AND etv1.sap_style_code = cdv.sap_style_code) > 0
UNION ALL
SELECT           etv2.sap_mpm_issue_type
       || '|' || etv2.sap_mpm_issue_value
       || '|' || etv2.sap_mpm_issue_desc
       || '|' || etv2.sap_mpm_issue_royalty_ind
  FROM (SELECT 'I' sap_mpm_issue_type
              ,etv1.sap_material sap_mpm_issue_value
              ,etv1.sap_material_desc sap_mpm_issue_desc
              ,DECODE(etv1.sap_dubbed_royalty_ind, 'N', 'n', 'X', 'N', etv1.sap_dubbed_royalty_ind) sap_mpm_issue_royalty_ind
          FROM (SELECT REGEXP_REPLACE(LTRIM(TRIM(SUBSTR(et.details, 1, 18)), 0), '[^ -~]', '') sap_material
                      ,REGEXP_REPLACE(REGEXP_REPLACE(TRIM(SUBSTR(et.details, 23, 40)), '[^ -~]', ''), ',', ' ') sap_material_desc
                      ,REGEXP_REPLACE(TRIM(SUBSTR(et.details, 279, 4)), '[^ -~]', '') sap_product_type
                      ,REGEXP_REPLACE(TRIM(SUBSTR(et.details, 283, 1)), '[^ -~]', '') sap_dubbed_royalty_ind
                      ,REGEXP_REPLACE(TRIM(SUBSTR(et.details, 635, 4)), '[^ -~]', '') sap_style_code
                  FROM wd_FI079_sap_mpm_issue_ext_tab et) etv1
              ,(SELECT SUBSTR(wvsm.sap_mpm_value, 4, 4) sap_product_type
                  FROM wd_valid_sap_mpm wvsm
                 WHERE wvsm.sap_mpm_type = 'M'
                   AND SUBSTR(wvsm.sap_mpm_value, 1, 3) IN (SELECT code FROM wd_code_detail WHERE code_type = 'SAP3')
              GROUP BY SUBSTR(wvsm.sap_mpm_value, 4, 4)) wvsmv
              ,(SELECT cd.code sap_style_code
                  FROM wd_code_detail cd
                 WHERE cd.code_type = 'SAP2') cdv
         WHERE etv1.sap_product_type = wvsmv.sap_product_type
           AND etv1.sap_style_code = cdv.sap_style_code
		) etv2
;

EOF1

err=$?
if [ $err -ne 0 ]; then
    echo ===================================================================== >> ${Output_File_Path}
    echo "ERROR: PROCESS WD_FI079_SAP_MPM_ISSUE_EXT_TAB SQL FAILED - error code = $err" >> ${Output_File_Path}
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