#!/bin/ksh
trap "kill -15 0; exit 15" 1 2 3 15

#-------------------------------------------------------------------------------------------------------------------------------
# Name:          wd_create_content_po_xml.ksh
# Description:   This script will preform the following:
#                   0.
#                   1.
#                   2.
#                   3.
#
# Scheduling:    DAILY (will be executed during nightly RMS batch process)
# Author:        Vit Setlur
# Date:          25-APR-2018
# Parameters:    One ==>
# Output:        standard logging.
# Notes:
# Revision History: 20-APR-2018: - Initial Code
#                   20-JUN-2018  - Added logic in CreatePO() function to find and rename (to poindbatch.xml) the latest content-po-xml file
#                   21-JUN-18:   - Added a date and timestamp to poindbatch.xml file in CreatePO() function.
#                                - "Touched" a dummy file with same file-name, but with an additional '.complete' extension.
#                   02-JUL-18:   - Modified CreatePO() func and added "chmod 777" to created files..
#                   29-AUG-18:   - Added check (if file content-xml file exists) and create "complete" file.
#                                - added "po" to output file name from poindbatch_YYYYMMDDHH24MISS.xml ==> poindbatch_po_YYYYMMDDHH24MISS.xml
#-------------------------------------------------------------------------------------------------------------------------------


#usage
usage()
{
    printf "\n\n Usage: ${0}  <CONNECT> <template_key> <xml-create-dir> \n"
    printf "   <CONNECT>        = User/PW \n"
    printf "   <template_key>   = WD_PO (or valid template-key) \n"
    printf "   <xml-create-dir> = WD_INTERFACE_WORK \n"
    echo
    exit 1
}

#main
if [ $# -ne 3 ]
then
    usage
    exit 1
fi

echo "`date +%Om-%Od-%Oy_%OH:%M:%S`: Start"

WDPR="${1}"
TemplKey="${2}"
TrgDir="${3}"

echo
echo =========================================================================
echo "START DATE-TIME ==>>> `date +%Om-%Od-%Oy_%OH:%M:%S`: Program:  ${0}!!!!"
echo =========================================================================
echo

CreatePO()
{
   sqlplus -s ${UP} <<-ENDSQL
     set echo off feedback off termout off verify off pages 0 lines 32000
     whenever sqlerror exit sql.sqlcode rollback
     whenever oserror exit SQL.OSCODE
     set echo off verify off feedback off
     set serveroutput on size unlimited
     set time on
     var prog_status number
     exec :prog_status := 0;

     --
     DECLARE
       I_template_key      WDPR.WD_S9T_FOLDER.TEMPLATE_KEY%TYPE   := '${1}';
       I_dir_name          VARCHAR2(128)                          := '${2}';
       L_program           VARCHAR2(255) := 'CreatePO';
       L_vdate             DATE          := get_vdate;
       O_error_message     RTK_ERRORS.RTK_TEXT%TYPE;
       IO_file_id          WDPR.WD_S9T_FOLDER.file_id%TYPE;
       I_file_path         VARCHAR2(255) := '';
       L_file              wd_s9t_file;

       l_get_purchase_type       RMSDAS.DEPS.purchase_type%TYPE  := NULL;
       PROC_ERROR                EXCEPTION;

     BEGIN
       --
       -- Initialize..
       WDPR.WD_S9T_PKG_SQL.INIT_S9T(IO_file_id, I_file_path, I_template_key);

       if WDPR.WD_CREATE_ORDER_SQL.BUILD_PO_CONT_XML(O_error_message,
                                                     IO_file_id,
                                                     I_template_key,
                                                     I_dir_name) = FALSE then
          dbms_output.put_line(O_error_message);
          :prog_status := 1;
          RAISE PROC_ERROR;
       end if;

       COMMIT;

       L_file := wd_s9t_file(IO_file_id);

       WD_S9T_PKG_SQL.SAVE_OBJ(L_file);
       WD_S9T_PKG_SQL.UPDATE_ODS(L_file, I_dir_name);
       WD_S9T_PKG_SQL.WRITE_OBJ_TO_FILE(IO_file_id);

       COMMIT;

     EXCEPTION
        when PROC_ERROR then
             dbms_output.put_line(SQLERRM || TO_CHAR(SQLCODE));
             ROLLBACK;
             :prog_status := 1;
             RAISE;
        when OTHERS then
             O_error_message := SQL_LIB.CREATE_MSG('PACKAGE_ERROR',
                                                   SQLERRM,
                                                   L_program,
                                                   to_char(SQLCODE));

             ROLLBACK;
             :prog_status := 1;
             RAISE;
     END;
     /

EXIT :prog_status;
ENDSQL

sql_status=$?

return ${sql_status}
} ## CreatePO()

CreatePO "${TemplKey}" "${TrgDir}" 2>&1
if [ $? -ne 0 ]
then
   echo "`date +%Om-%Od-%Oy_%OH:%M:%S`: ${0}  - ERROR in ${0} CreatePO()"
   exit 1
else
       (
       ## Get directory path for external...
       sqlplus -s ${UP} <<-ENDSQL
       SET HEADING OFF FEEDBACK OFF VERIFY OFF SHOWMODE OFF
       SET PAGESIZE 0 LINESIZE 550 SQLPROMPT "" ECHO OFF TERMOUT OFF
       select directory_path from dba_directories where directory_name = '${TrgDir}';
       QUIT;
ENDSQL
    ) | read CONT_XML_DIR

    ## find ${CONT_XML_DIR} -name "${1}_${sql_status}.xml" -exec mv {} ${CONT_XML_DIR}/poindbatch.xml \; 2>&1
    DTtime=`date '+%Y%m%d%H%M%S'`
    
    ## Check if content-xml file exists...
    if [ -f "`find ${CONT_XML_DIR} -type f -name "${TemplKey}_*.xml" -printf '%T+ %p\n' | sort -r | head -n1 | awk '{print $2}' 2>/dev/null`" ]
    then
       find ${CONT_XML_DIR} -type f -name "${TemplKey}_*.xml" -printf '%T+ %p\n' | sort -r | head -n1 | awk '{print $2}' | xargs -I '{}' mv '{}' "${CONT_XML_DIR}/poindbatch_po_${DTtime}.xml" 2>/dev/null
       touch "${CONT_XML_DIR}/poindbatch_po_${DTtime}.xml.complete" 2>/dev/null

       find ${CONT_XML_DIR} -type f -name "${TemplKey}_*.ods"  -printf '%T+ %p\n' | sort -r | head -n1 | awk '{print $2}' | xargs -I '{}' chmod 777 '{}'
       chmod 777 "${CONT_XML_DIR}/poindbatch_po_${DTtime}.xml" "${CONT_XML_DIR}/poindbatch_po_${DTtime}.xml.complete" 2>/dev/null
    else
       echo "`date +%Om-%Od-%Oy_%OH:%M:%S`: ${0}  - NO ${CONT_XML_DIR}/poindbatch_po.xml file created!!!"
    fi
fi

echo
echo =========================================================================
echo "END DATE-TIME ==>>> `date +%Om-%Od-%Oy_%OH:%M:%S`: Program:  ${0}!!!!"
echo =========================================================================
echo

exit
