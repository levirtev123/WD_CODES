#!/bin/ksh
trap "kill -15 0; exit 15" 1 2 3 15

#-------------------------------------------------------------------------------------------------------------------------------
# Name:          wd_assist_create_content_xml.ksh
# Description:   This script will preform the following:
#                   0. Fetches target-dir path based on 3rd parm: <xml-create-dir-name>
#                   1. Invokes package-function WD_CREATE_ORDER_SQL.CREATE_ASSIST_SPREADSHEET which builds content-xml file in <xml-create-dir-name>
#                   2. Find the latest content-xml file produced from above and rename to replindbatch_YYYYMMDDHH24MISS.xml
#                   2. Tounch an empty file with the same date-timestamp as poindbatch_YYYYMMDDHH24MISS.xml.complete
#                   3. chmod 777 both files
#
#-------------------------------------------------------------------------------------------------------------------------------


#usage
usage()
{
    printf "\n\n Usage: ${0}  <CONNECT> <template_key> <xml-create-dir> \n"
    printf "   <CONNECT>        = User/PW \n"
    printf "   <template_key>   = WD_REPL (or valid template-key) \n"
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

CreateAssist()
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
       I_row_min           NUMBER := '${3}';
       I_row_max           NUMBER := '${4}';
       L_program           VARCHAR2(255) := 'CreateOrder - ASSIST_SPREADSHEET';
       L_params            logger.tab_param;
       L_vdate             DATE          := get_vdate;
       O_error_message     RTK_ERRORS.RTK_TEXT%TYPE;
       IO_file_id          WDPR.WD_S9T_FOLDER.file_id%TYPE;
       I_file_path         VARCHAR2(255) := '';
       L_file              wd_s9t_file;
     
       PROC_ERROR                EXCEPTION;

     BEGIN
       --
       if WDPR.WD_CREATE_ORDER_SQL.CREATE_ASSIST_SPREADSHEET(O_error_message,
                                                       I_template_key,
                                                       I_dir_name) = FALSE then
          dbms_output.put_line(O_error_message);
          :prog_status := 1;
          RAISE PROC_ERROR;
       end if;

       COMMIT;

     EXCEPTION
        when PROC_ERROR then
             O_error_message := SQL_LIB.CREATE_MSG('PACKAGE_ERROR',
                                                   SQLERRM,
                                                   L_program,
                                                   to_char(SQLCODE));

             dbms_output.put_line(O_error_message);
             ROLLBACK;
             :prog_status := 1;
             RAISE;
        when OTHERS then
             O_error_message := SQL_LIB.CREATE_MSG('PACKAGE_ERROR',
                                                   SQLERRM,
                                                   L_program,
                                                   to_char(SQLCODE));
             dbms_output.put_line(O_error_message);
             ROLLBACK;
             :prog_status := 1;
             RAISE;
     END;
     /

EXIT :prog_status;
ENDSQL

sql_status=$?

return ${sql_status}
} ## CreateAssist()
 	 
CreateAssist "${TemplKey}" "${TrgDir}" 2>&1
if [ $? -ne 0 ]
then
   echo "`date +%Om-%Od-%Oy_%OH:%M:%S`: ${0}  - ERROR in ${0} CreateAssist()"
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

    ## find and rename file...
    DTtime=`date '+%Y%m%d%H%M%S'`
    find ${CONT_XML_DIR} -type f -name "${TemplKey}_*.xml" -printf '%T+ %p\n' | sort -r | head -n1 | awk '{print $2}' | xargs -I '{}' mv '{}' "${CONT_XML_DIR}/poindbatch_po_exp_${DTtime}.xml" 2>/dev/null
    touch "${CONT_XML_DIR}/poindbatch_po_exp_${DTtime}.xml.complete" 2>/dev/null

    find ${CONT_XML_DIR} -type f -name "${TemplKey}_*.ods"  -printf '%T+ %p\n' | sort -r | head -n1 | awk '{print $2}' | xargs -I '{}' chmod 777 '{}'
    chmod 777 "${CONT_XML_DIR}/poindbatch_po_exp_${DTtime}.xml" "${CONT_XML_DIR}/poindbatch_po_exp_${DTtime}.xml.complete" 2>/dev/null
fi

echo
echo =========================================================================
echo "END DATE-TIME ==>>> `date +%Om-%Od-%Oy_%OH:%M:%S`: Program:  ${0}!!!!"
echo =========================================================================
echo

exit
