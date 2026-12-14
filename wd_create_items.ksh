#!/bin/ksh
trap "kill -15 0; exit 15" 1 2 3 15

######################################################################################################################################
###
###  Name        : wd_create_items.ksh
###  Author      : Vittal Setlur
###  Date        : 06 July, 2011
###  Description : This is a master script used in the Auto-Item_Induction process.
###                This script does the following:
###                    MERGE   : Merges data from the external tables to regular tables in the WDPR schema (WD_IC_* tables)
###                    CREATE  : Reads WD_IC_ITEM table and creates items and inserts/updates item specific ancillary information.
###                    REPORT  : Produces a report of the Auto-Item_Induction run in the form of a pipe delimited CSV file and emails
###                    ARCHIVE : Archives file to the inbound archive directory
###                    PURGE   : Purges date from the WD_IC_* tables that are older than the passed in days.
###
###  Revision History:
###    23-OCT-14  Replaced:
###                   echo
###               With:
###                   echo -e
###                   -- This is a nuance to Linux.  The -e is used so that echo can properly represent backslash escapes
###                   -- characters like \n and \t otherwise those characters would be represented as literal characters
###               --kendl002
###    23-OCT-14  Replaced hardcoded directory path:
###                   /u02/interfaces
###               With:
###                   BASE_INTF_DIR=${3}
###                   -- To take advantage of base directory path being passed as a parameter
###               --kendl002
###    23-OCT-14  Added:
###                   BASE_INTF_DIR=${3}
###                   -- To the MERGE|REPORT case option to accommodate a request to have the directory path passed as a parameter
###                   -- versus being hardcoded
###               --kendl002
###    06-APR-12  Added:
###                   --
###                   -- Delete orphan records in the wd_ic_item_err table.  Due like to the user not using the automated process
###                   -- to correct the item create process 
###                   -- RM12184901/C58099
###                   --
###                   DELETE wdpr.wd_ic_item_err wiie
###                    WHERE NOT EXISTS (SELECT 1
###                                        FROM wdpr.wd_ic_item wii
###                                       WHERE wii.item = wiie.item);
###                   --
###                   -- Delete item create records that have been in an error status for more than one week. This usually occurs
###                   -- when an item is not approved at the time of the initial run (hence the error status) and the user makes a
###                   -- corection manually.
###                   -- RM12184901/C58099
###                   --
###                   DELETE wdpr.wd_ic_item
###                    WHERE TRUNC(run_date) < &Vdt - 7
###                      AND status_flag='E';
###                   --
###                   -- Order create records of a status of null; versus passed; occur when Items fail to be approved. 
###                   -- Users create the POs manually at that point and these null records are an issue as orders may get created 
###                   -- when the items are corrected/approved, but the user does not know. At this time, business is not able to 
###                   -- identify and use these "phantom" orders that may be generated; preferring to create them manually.
###                   -- Delete order records with a status of NULL that are older than the current VDate
###                   -- RM12184901/C58099
###                   --
###                   DELETE wdpr.wd_ic_order wio
###                    WHERE TRUNC(run_date) < &Vdt - 1
###                      AND status_flag IS NULL;
###               --kendl002
###    17-APR-12  Added:
###                   # Report_on_discarded_records
###                   # Since we have added a condition to not load any wd_ic_item_ext records when the inner_pack_qty equals zero,
###                   # we need to attach any records that were not loaded to the report with a "INVALID INNER_PACK QTY" error message
###                   attach_discarded_records "ITEM" >> ${LOG}
###                  
###                   #################################
###                   # REPORT ON DISCARDED RECORDS
###                   #################################
###                   attach_discarded_records()
###                   {
###                     #########################################################################################
###                     # Note: Written as a case statement to accommodate future additions to this function.
###                     #########################################################################################
###                       case $1 in 
###                           ITEM)
###                               if [ -z "${REPFILEITEM}" ]
###                               then
###                                   REPFILEITEM="${ICOUT}/wd_ic_item_create.csv"
###                                   touch ${REPFILEITEM}
###                                   chmod 777 ${REPFILEITEM}
###                               fi
###                   
###                               if [ -s ${itemDiscardFile} ]    #File exists and is not empty
###                               then
###                                   awk \ 
###                                   'BEGIN { "date +%m-%d-%Y" | getline runDate }
###                                   {
###                                       while( (getline < FILENAME) > 0)
###                                       {
###                                           split($0, line, "|")
###                                           refNbr=line[1]
###                                           parentGrpCd=line[3]
###                                           tempItemId=line[4]
###                                           item=line[5]
###                                           innerPackQty=line[47]
###                                           item_parent=""
###                                           statusFlag="Error"
###                                           printf("%s|%s|%s|%s|%s|%s|%s|Inner Pack value cannot be %s\n", refNbr, parentGrpCd, tempItemId, item, 
###                                                                                                         itemParent, statusFlag, runDate, innerPackQty)
###                                       }
###                                   }' ${itemDiscardFile} >> ${REPFILEITEM}
###                   
###                                   unset itemDiscardFile
###                                   ;;
###                               fi
###                       esac
###               To report on discarded records in the wd_ic_item_ext table that can occur when inner_pack qty equals zero.
###               IM202488
###               --kendl002
###    22-JUN-12  Modified:
###               Realigned the DELETE statements in the Purge() function as not to create an out of sync issue (orphan records) in the WD_IC_ITEM_UDA, 
###               WD_IC_ITEM_ERR or WD_IC_CUSTOMER tables.  Prior to this realignment, the possibility of creating orphan records in the WD_IC_ITEM_UDA, 
###               WD_IC_ITEM_ERR and WD_IC_CUSTOMER tables existed because NEW DELETE statements for WD_IC_ITEM and WD_IC_ORDER were added after the DELETE
###               statements for WD_IC_ITEM_UDA, WD_IC_ITEM_ERR and WD_IC_CUSTOMER had occurred.  Now, the DELETE statements are group so that all 
###               deletions for WD_IC_ITEM occur before the DELETE statements for WD_IC_ITEM_ERR and WD_IC_ITEM_UDA and all deletions for WD_IC_ORDER 
###               occur before the DELETE statement for WD_IC_CUSTOMER.
###               This came to light during the research for C79187.
###               C79187
###               --kendl002
###    22-JUN-12  Added:
###                   --
###                   -- Please create a daily job similar to the one that purges unused NULL order reocrds (RM12184901). Please delete any unused 
###                   -- item create records after 3 days.  This will eliminate them from the daily reporting; users would not be trying to use 
###                   -- that ref# again after that timeframe.  Delete item records with a status of NULL that are three days older than the current VDate
###                   -- RM12260192/C79187
###                   --
###                   DELETE wdpr.wd_ic_item
###                    WHERE TRUNC(run_date) < &Vdt - 3
###                      AND status_flag IS NULL;
###                   --
###               C79187
###               --kendl002
###    27-JUN-12  Added:
###                   BEGIN
###                   DBMS_OUTPUT.PUT_LINE(CHR(9)|| SQL%ROWCOUNT ||' records deleted from wd_ic_item ('|| to_number(${days}) ||' days older than '|| &Vdt ||' with a status of ''P'').');
###                   DBMS_OUTPUT.PUT_LINE(CHR(9)|| SQL%ROWCOUNT ||' records deleted from wd_ic_item (7 days older than '|| &Vdt ||' with a status of ''E'').');
###                   DBMS_OUTPUT.PUT_LINE(CHR(9)|| SQL%ROWCOUNT ||' records deleted from wd_ic_item (3 days older than '|| &Vdt ||' with a status of NULL).');
###                   DBMS_OUTPUT.PUT_LINE(CHR(9)|| SQL%ROWCOUNT ||' records deleted from wd_ic_item_uda (where the parent record no longer exists in wd_ic_item).');
###                   DBMS_OUTPUT.PUT_LINE(CHR(9)|| SQL%ROWCOUNT ||' records deleted from wd_ic_order ('|| to_number(${days}) ||' days older than '|| &Vdt ||' with a status of ''P'').');
###                   DBMS_OUTPUT.PUT_LINE(CHR(9)|| SQL%ROWCOUNT ||' records deleted from wd_ic_order (that are older than '|| &Vdt ||' with a status of NULL).');
###                   DBMS_OUTPUT.PUT_LINE(CHR(9)|| SQL%ROWCOUNT ||' records deleted from wd_ic_customer (where the parent record no longer exists in wd_ic_order).');
###                   DBMS_OUTPUT.PUT_LINE(CHR(9)|| SQL%ROWCOUNT ||' records updated in wd_ic_item (items that have been corrected via the GUI).');
###                   DBMS_OUTPUT.PUT_LINE(CHR(9)|| SQL%ROWCOUNT ||' records deleted from wd_ic_item_err (items that have been corrected via the GUI).');
###                   DBMS_OUTPUT.PUT_LINE(CHR(9)|| SQL%ROWCOUNT ||' records deleted from wd_ic_item_err (where the parent record no longer exists in wd_ic_item).');
###                   END;
###               Added the above DBMS_OUTPUT.PUT_LINE statements to record how many records were being deleted from the tables.  Currently there is no 
###               record of what was being deleted.
###               C79187
###               --kendl002
###
###     28-AUG-12  Added:
###                --
###                DELETE wdpr.wd_ic_item_uda wiiu
###			           WHERE NOT EXISTS (SELECT 1
###					            		 FROM uda u
###						                 WHERE to_char(u.uda_id) = ltrim(wiiu.uda_id,'0'));
###	  
###                DBMS_OUTPUT.PUT_LINE(CHR(9) || SQL%ROWCOUNT || ' records deleted from wd_ic_item_uda (where uda does not exist).');
###                --
###                RM12354018 - Create a purge for WD_IC_ITEM_UDA for bad uda's.
###                --charj016
###
###
###     15-FEB-18 Cloud Changes:
###     09-APR-18: Added delete from WD_IC_ERROR table in "Purge" function
###     11-APR-18: Added New function (GETRMSITEMNUM) to retrive RMS item numbers from the cloud
###     20-APR-18: Added Update to WD_IC_ORDER table in func: GETRMSITEMNUM
###     10-MAY-18: - Modified GETRMSITEMNUM  update WDPR.WD_IC_ITEM_new below removed temp_item_id and added parent_grp_cd for item_parent update
###                - Modified Create Item function to call package with new parms.
###     25-MAY-18: - Added logic in MERGE section to remove ctrl-M charac from file and copy files to WD_INTERFACE_DATA folder.
###                - removed old copt from ICIN to WD_INTERFACE_DATA folder.
###     29-MAY-18: - Removed $0 from L_program assignment in func: WD_PreValidate 
###     11-JUN-18: - Fixed assignmet for ARCH in GETRMSNEXTITEMNUM function. 
###                  UC4 was failing because $BASE_INTF_DIR" was not set properly.
###                - Replaced QUIT (from sqlplus) with EXIT O_prog_status in CreateItem function
###     14-JUN-18: - Added logic in CreateItem() function to find and rename (to iindbatch.xml) the latest content-xml file
###     21-JUN-18: - Added a date and timestamp to iindbatch.xml file in CreateItem() function.
###                - "Touched" a dummy file with same file-name, but with an additional '.complete' extension.
###     10-SEP-18: - Modified WD_PreValidate added condition and new call to WD_CREATE_ITEM.PREVALIDATION_DUP proc to check for VAL_DUPS
###                - Modified PREVALIDATION section added new call to WD_PreValidate for VAL_DUPS
###                - Modified package: WD_CREATE_ITEM added new proc: PREVALIDATION_DUP to check for dup article-nbrs.
###     13-SEP-18  - Modified report section - fixed issue with assignemnts in the Order section.
######################################################################################################################################

date

PROGRAM=`basename $0`
USAGE="\n 
         ##################################################################\n
         USAGE:             \n\n
              For CREATE: \n
              ==========  \n
                       $PROGRAM <option> <connect> <template_key> <xml-create-dir> \n
                         option           = CREATE       \n
                         connect          = user/pass@db \n
                         template_key     = WD_IC_ITEM (or WD_ISU_TEST_IM)  \n
                         content xml dir  = WD_INTERFACE_WORK \n\n
              For MERGE or REPORT: \n
              ==========================  \n
                       $PROGRAM <option> <connect> \n
                         option             = MERGE or REPORT \n
                         connect            = user/pass@db \n
                         parallel threads = 1 through 5 \n\n
                         base-interface-dir = base directory path for input/output files \n\n
              For PREVALIDATION: \n
              ==========================  \n
                       $PROGRAM <option> <connect> \n
                         option             = PREVALIDATE \n
                         connect            = user/pass@db (UP) \n
                         parallel threads = 1 through 10 \n\n
              For GETRMSITEMNUM: \n
              ==========================  \n
                       $PROGRAM <option> <connect> \n
                         option             = GETRMSITEMNUM \n
                         connect            = user/pass@db (UP) \n
                         archive-dir        = <archive-dir-path> \n\n
              For PURGE: \n
              ==========================  \n
                       $PROGRAM <option> <connect> <days> \n
                         option           = MERGE or REPORT \n
                         connect          = user/pass@db \n
                         days             = Purge before number of days \n\n
              For ARCHIVE:                           \n
              ===========                            \n
                       $PROGRAM <option> <file_nm> <source-dir> <target-dir> \n
                         option           = ARCHIVE       \n
                         file_nm          = File Name (ex: wd_ic_*.txt or wd_*.csv ) \n
                         source-dir       = Source Directory \n
                         target-dir       = Target Directory \n\n
         ##################################################################\n"


# Option MERGE or CREATE or ARCHIVE or REPORT or PURGE
option="${1}"

case ${option} in
                 CREATE|ARCHIVE)
                                     if [ $# -ne 4 ]
                                     then
                                        echo Number of input parameters: $#
                                        echo -e $USAGE
                                        exit 1
                                     fi
                                     ;;

                         PURGE)
                                     if [ $# -ne 3 ]
                                     then
                                        echo Number of input parameters: $#
                                        echo -e $USAGE
                                        exit 1
                                     fi
                                     ;;

                   MERGE|REPORT)
                                     if [ $# -ne 3 ]
                                     then
                                        echo Number of input parameters: $#
                                        echo -e $USAGE
                                        exit 1
                                     fi
                                     BASE_INTF_DIR=${3}
                                     ;;
                   PREVALIDATE)
                                     if [ $# -ne 3 ]
                                     then
                                        echo Number of input parameters: $#
                                        echo -e $USAGE
                                        exit 1
                                     fi
                                     ;;
                 GETRMSITEMNUM)
                                     if [ $# -ne 3 ]
                                     then
                                        echo Number of input parameters: $#
                                        echo -e $USAGE
                                        exit 1
                                     fi
                                     ;;
                              *)
                                     echo
                                     echo "Bad option used..."
                                     echo -e ${USAGE}
                                     exit 1
                                     ;;

esac

# Connect string....
WDPR="${2}"


case ${option} in
      PREVALIDATE)
          # Define Number of Threads....
          NUM_THREADS="${3}"

          # Assign default number of threads if above returns NULL; Used "3" here...
          if [[ -z "$NUM_THREADS" ]]
          then
             NUM_THREADS=2
          fi

          ;;
esac

# Initialize variables....
let NumProc=0
let TotProc=0

# Log file...
#LOG="$MMHOME/log/wd_create_items_`date '+%Y%m%d'.log"
log_date=$(date +"%Y%m%d")
LOG="$MMHOME/log/wd_create_items_$log_date.log"

# Error file...
ERR="$MMHOME/error"

# Archive Dir...
ARCH="${BASE_INTF_DIR}/outbound/archive/item_create"

# Outbound files...
ICOUT="${BASE_INTF_DIR}/outbound/item_create"

# Inbound files..
ICIN="${BASE_INTF_DIR}/inbound/item_create"

# Date...
DT=`date +"%Y%m%d"`
DTT=`date +"%Y%m%d_%H%M%S"`

echo "  " >> ${LOG}
echo "-- ==========================================================================" >> ${LOG}
echo "Start ${0}: ${option}  `date`" >> ${LOG}
chmod 777 ${LOG}

## Get external directory path...
case ${option} in
           MERGE|GETRMSITEMNUM)
                       (
                         ## Get directory path for external...
                         sqlplus -s $UP <<-ENDSQL
                         SET HEADING OFF FEEDBACK OFF VERIFY OFF SHOWMODE OFF
                         SET PAGESIZE 0 LINESIZE 550 SQLPROMPT "" ECHO OFF TERMOUT OFF
                         select directory_path from dba_directories where directory_name = 'WD_INTERFACE_DATA';
                         QUIT;
ENDSQL
                       ) | read WD_INTERFACE_DATA
                       ;;
esac
                          

Merge()
{
 (
  $ORACLE_HOME/bin/sqlplus -s $UP <<-FINI
  set echo off feedback off termout off verify off pages 0 lines 5000
  clear buffer;
  set serveroutput on size 500000
  whenever sqlerror exit 1
  var status number
  DECLARE
    O_error_message  RTK_ERRORS.RTK_TEXT%TYPE;
    l_table          VARCHAR2(50) := '${1}';
    O_status         VARCHAR2(1);
    O_count          NUMBER;
    L_program        varchar2(64)     := 'Anon Block - MERGE';
  BEGIN
    WDPR.WD_CREATE_ITEM_SQL.MERGE (O_error_message,
                                   O_status,
                                   l_table,
                                   O_count);
    if O_status = 'S' then
       DBMS_OUTPUT.PUT_LINE('MERGE_SUCCESS: '||O_count||' rows of '||l_table||' table merged');
       :status := 0;
    else
       DBMS_OUTPUT.PUT_LINE('MERGE_FAILURE: '|| l_table||' '||O_error_message);
       :status := 1;
    end if;

    if (O_status = 'S' and l_table = 'WD_IC_ITEM') then
       DELETE WDPR.wd_ic_item_err we
       WHERE EXISTS (select 1 
                       from wd_ic_item wi 
                      where wi.ref_nbr = we.ref_nbr 
                        and wi.parent_grp_cd = we.parent_grp_cd 
                        and wi.temp_item_id = we.temp_item_id 
                        and wi.status_flag is null
                    );
       DBMS_OUTPUT.PUT_LINE('DEBUG: Deleted from WD_IC_ITM_ERR table');
    end if;
    COMMIT;

  EXCEPTION
    when OTHERS then
       O_error_message := SQL_LIB.CREATE_MSG('PACKAGE_ERROR',
                                              SQLERRM,
                                              L_program,
                                              to_char(SQLCODE));
  END;
  /

  EXIT :status

FINI
 )

} # end merge

CreateItem()
{
 ( 
  $ORACLE_HOME/bin/sqlplus -s $UP <<-ENDSQL
  WHENEVER SQLERROR EXIT SQL.SQLCODE rollback
  WHENEVER OSERROR EXIT SQL.OSCODE rollback
  set echo off feedback off termout off verify off pages 0 lines 32000 def off
  clear buffer;
  set serveroutput on size unlimited

  var O_prog_status number
  exec :O_prog_status := 0;
  DECLARE
    I_template_key   WDPR.WD_S9T_FOLDER.TEMPLATE_KEY%TYPE := '${1}';
    I_dir_name       VARCHAR2(128)                        := '${2}';
    L_vdate          DATE                                 := get_vdate;
    O_error_message  RTK_ERRORS.RTK_TEXT%TYPE;
    L_program        varchar2(64)                         := 'Anonymous-Create-ContentXML';
    IO_file_id       WDPR.WD_S9T_FOLDER.file_id%TYPE;
    I_file_path      VARCHAR2(255)                        := '';
    L_file           wd_s9t_file;
    PROC_ERROR       EXCEPTION;

  BEGIN
    
    WDPR.WD_S9T_PKG_SQL.INIT_S9T(IO_file_id, I_file_path, I_template_key);

    if WDPR.WD_CREATE_ITEM_SQL.BUILD_CONT_XML(O_error_message,
                                              IO_file_id,
                                              I_template_key,
                                              I_dir_name) = FALSE then
       dbms_output.put_line(O_error_message);
       :O_prog_status := 1;
       RAISE PROC_ERROR;
    end if;

    COMMIT;

    L_file := wd_s9t_file(IO_file_id);

    WD_S9T_PKG_SQL.SAVE_OBJ(L_file);
    WD_S9T_PKG_SQL.UPDATE_ODS(L_file, I_dir_name);
    WD_S9T_PKG_SQL.WRITE_OBJ_TO_FILE(IO_file_id);

    COMMIT;

    -- dbms_output.put_line('L_file =====> '|| L_file.FILE_NAME);
    -- dbms_output.put_line('IO_file_id =====> '|| IO_file_id);
    
  EXCEPTION
     when PROC_ERROR then
          dbms_output.put_line(SQLERRM || TO_CHAR(SQLCODE));
          ROLLBACK;
          :O_prog_status := 1;
          RAISE;
     when OTHERS then
        O_error_message := SQL_LIB.CREATE_MSG('PACKAGE_ERROR',
                                              SQLERRM,
                                              L_program,
                                              to_char(SQLCODE));

       -- API_LIBRARY.HANDLE_ERRORS(O_status_code,
       --                           O_error_message,
       --                           API_LIBRARY.FATAL_ERROR,
       --                           L_program);
       ROLLBACK;
       :O_prog_status := 1;
       RAISE;
  END;
/

EXIT :O_prog_status;

ENDSQL
 )

 sql_status=$?
 if [ "${sql_status}" == 1 ]
 then
    echo "`date +%Om-%Od-%Oy_%OH:%M:%S`: ${0} - CreateItem - Errors!!"
 else
    (
       ## Get directory path for external...
       sqlplus -s $UP <<-ENDSQL
       SET HEADING OFF FEEDBACK OFF VERIFY OFF SHOWMODE OFF
       SET PAGESIZE 0 LINESIZE 550 SQLPROMPT "" ECHO OFF TERMOUT OFF
       select directory_path from dba_directories where directory_name = '${2}';
       QUIT;
ENDSQL
    ) | read CONT_XML_DIR

    ## find ${CONT_XML_DIR} -name "${1}_${sql_status}.xml" -exec mv {} ${CONT_XML_DIR}/iindbatch.xml \; 2>&1
    DTtime=`date '+%Y%m%d%H%M%S'`
    find ${CONT_XML_DIR} -type f -name "${1}_*.xml" -printf '%T+ %p\n' | sort -r | head -n1 | awk '{print $2}' | xargs -I '{}' mv '{}' "${CONT_XML_DIR}/iindbatch_${DTtime}.xml" 2>/dev/null
    touch "${CONT_XML_DIR}/iindbatch_${DTtime}.xml.complete" 2>/dev/null
  fi

  return ${sql_status}

} # End CreateItem

Report()
{

  case ${1} in
       ITEM)   
               (
                 $ORACLE_HOME/bin/sqlplus -s $UP <<-ENDSQL>${REPFILEITEM}
                 SET ECHO OFF TERMOUT OFF VERIFY OFF FEEDBACK OFF
                 set head off lines 270 pages 0
                 col Rep form a250 trunc
                 select 'Ref Nbr'||'|'||'parent_grp_cd'||'|'||'temp_item_id'||'|'||'item'||'|'||'item_parent'||'|'||'status_flag'||'|'||'run_date'||'|'||'err_msg' as Rep
                 from dual
                 /
                 select (case when wii.ref_nbr is null then wie.ref_nbr else wii.ref_nbr
                         end) ||'|'||
                        (case when wii.parent_grp_cd is null then wie.parent_grp_cd else wii.parent_grp_cd
                         end) ||'|'||
                        (case when wii.temp_item_id is null then wie.temp_item_id else wii.temp_item_id
                         end) ||'|'||
                        (case when wii.item is null then wie.item else wii.item
                         end) ||'|'||
                        (case when wii.item_parent is null then wie.item_parent else wii.item_parent
                         end) ||'|'||
                        DECODE(wii.status_flag, 'P', 'Passed', 'E', 'Error', 'Error') ||'|'||
                        TO_CHAR(wii.run_date, 'MM-DD-YYYY') ||'|'||
                        NVL(wie.err_msg, 'No Error') Rep
                   from (select * from wd_ic_item where trunc(run_date) = trunc(get_vdate)) wii
                        full outer join
                        (select * from wd_ic_item_err where process = 'IC' and trunc(run_date) = trunc(get_vdate)) wie
                     on ( wii.temp_item_id  = wie.temp_item_id
                          and wii.parent_grp_cd  = wie.parent_grp_cd
                          and NVL(wii.item, -999) = NVL(wie.item, -999))
                   order by 1
                 /
                 QUIT;
ENDSQL
               )

               if [ $? == 0 ]
               then
                  echo "Report ${REPFILEITEM} created successfully....."
               fi
               ;;

     ORDER)   
               (
                 $ORACLE_HOME/bin/sqlplus -s $UP <<-ENDSQL>${REPFILEORDER}
                 SET ECHO OFF TERMOUT OFF VERIFY OFF FEEDBACK OFF
                 set head off lines 300 pages 0
                 select 'temp_po_id' || '|' ||
                        'temp_item_id' ||'|'||
                        'item_from_item' ||'|'||
                        'item_from_order' ||'|'||
                        'item_status' ||'|'||
                        'order_type' ||'|'||
                        'whse_nbr' ||'|'||
                        'store_nbr' ||'|'||
                        'order_qty' ||'|'||
                        'order_no' ||'|'||
                        'alloc_no' ||'|'||
                        'status' ||'|'||
                        'err_msg' ||'|'||
                        'run_date' as Rep 
                   from dual
                 /
                 select sub1.temp_po_id || '|' ||
                        sub1.temp_item_id ||'|'||
                        sub1.item_from_item ||'|'||
                        sub1.item_from_order ||'|'||
                        sub1.item_status ||'|'||
                        sub1.order_type ||'|'||
                        sub1.whse_nbr ||'|'||
                        sub1.store_nbr ||'|'||
                        sub1.order_qty ||'|'||
                        sub1.order_no ||'|'||
                        sub1.alloc_no ||'|'||
                        sub1.status ||'|'||
                        sub1.err_msg ||'|'||
                        TO_CHAR(sub1.run_date, 'MM-DD-YYYY') Rep
                 from (
                 select iro.temp_po_id,
                        iro.temp_item_id, 
                        iri.item item_from_item, 
                        iro.item item_from_order, 
                        iem.status item_status, 
                        iro.order_type, 
                        iro.whse_nbr, 
                        iro.store_nbr, 
                        iro.order_qty, 
                        iro.order_no, 
                        alc.alloc_no,
                        CASE WHEN iem.status = 'A' THEN NVL2(ire.err_msg,'Error','Passed') 
                             ELSE 'Skipped'
                             END status,
                        ire.err_msg,
                        iro.run_date
                   from wd_ic_order iro  
                   join wd_ic_order_ext iroe on (iroe.temp_item_id = iro.temp_item_id and iroe.temp_po_id = iro.temp_po_id)
                cross join period p
                 left join wd_ic_item iri on (iri.temp_item_id = iro.temp_item_id)  
                 left join item_master iem on (iri.item = iem.item)  
                 left join wd_order_model_alc alc on (iri.item = alc.item and 
                                                      iro.order_no = alc.order_no and 
                                                      iro.whse_nbr = alc.from_loc and 
                                                      iro.store_nbr = alc.to_loc)
                 left join (select distinct temp_item_id, 
                                            run_date, 
                                            err_msg 
                              from wd_ic_item_err 
                             where process = 'OC') ire on (iro.temp_item_id = ire.temp_item_id)
                    where (   trunc(iro.run_date) = trunc(p.vdate)
                           or iro.run_date is NULL)
                       ) sub1 
                 order by 1 asc
                 /
                 QUIT;

ENDSQL
               )

               if [ $? == 0 ]
               then
                  echo "Report ${REPFILEORDER} created successfully....."
               fi
    
               ;;

         *)
               echo -e ${USAGE}
               ;;
  esac

} ## End Report()



#################################
# REPORT ON DISCARDED RECORDS
#################################
attach_discarded_records()
{
  #########################################################################################
  # Note: Written as a case statement to accommodate future additions to this function.
  #########################################################################################
    case $1 in 
        ITEM)
            itemDiscardFile=${BASE_INTF_DIR}/external/logs/wd_ic_item.dsc
            if [ -z "${REPFILEITEM}" ]
            then
                REPFILEITEM="${ICOUT}/wd_ic_item_create.csv"
                touch ${REPFILEITEM}
                chmod 777 ${REPFILEITEM}
            fi

            if [  -s ${itemDiscardFile} ]    #File exists and is not empty
            then
                awk 'BEGIN { "date +%m-%d-%Y" | getline runDate }
                {
                    while( (getline < FILENAME) > 0)
                    {
                        split($0, line, "|")
                        refNbr=line[1]
                        parentGrpCd=line[3]
                        tempItemId=line[4]
                        item=line[5]
                        innerPackQty=line[47]
                        item_parent=""
                        statusFlag="Error"
                        printf("%s|%s|%s|%s|%s|%s|%s|Inner Pack value cannot be %s\n", refNbr, parentGrpCd, tempItemId, item, 
                                                                                       itemParent, statusFlag, runDate, innerPackQty)
                    }
                }' ${itemDiscardFile} >> ${REPFILEITEM}

                unset itemDiscardFile
            fi
            ;;
    esac
}



Purge()
{

 days=${1}
 (
  $ORACLE_HOME/bin/sqlplus -s $UP <<-FINI
  set echo off feedback off termout off verify off pages 0 lines 5000
  clear buffer;
  set serveroutput on size 500000
  def Vdt=get_vdate()
  BEGIN
      DELETE wdpr.wd_ic_item 
       WHERE TRUNC(run_date) < &Vdt - TO_NUMBER(${days})
         AND status_flag = 'P';

      DBMS_OUTPUT.PUT_LINE(CHR(9) || SQL%ROWCOUNT || ' records deleted from wd_ic_item ('|| to_number(${days}) ||' days older than ' || &Vdt || ' with a status of ''P'').');
      --
      -- Delete item create records that have been in an error status for more than one week. This usually occurs
      -- when an item is not approved at the time of the initial run (hence the error status) and the user makes a
      -- corection manually.
      -- RM12184901/C58099
      --
      DELETE wdpr.wd_ic_item
       WHERE TRUNC(run_date) < &Vdt - 7
         AND status_flag='E';

      DBMS_OUTPUT.PUT_LINE(CHR(9) || SQL%ROWCOUNT || ' records deleted from wd_ic_item (7 days older than ' || &Vdt || ' with a status of ''E'').');
      --
      -- Please create a daily job similar to the one that purges unused NULL order records (RM12184901). Please delete any unused 
      -- item create records after 3 days.  This will eliminate them from the daily reporting; users would not be trying to use 
      -- that ref# again after that timeframe.  Delete item records with a status of NULL that are three days older than the current VDate
      -- RM12260192/C79187
      --
      DELETE wdpr.wd_ic_item
       WHERE TRUNC(run_date) < &Vdt - 3
         AND status_flag IS NULL;

      DBMS_OUTPUT.PUT_LINE(CHR(9) || SQL%ROWCOUNT || ' records deleted from wd_ic_item (3 days older than ' || &Vdt || ' with a status of NULL).');

	  --
	  
      DELETE wdpr.wd_ic_item_uda wiiu
       WHERE NOT EXISTS (SELECT 1
                           FROM wdpr.wd_ic_item wii
                          WHERE wii.temp_item_id = wiiu.temp_item_id);

      DBMS_OUTPUT.PUT_LINE(CHR(9) || SQL%ROWCOUNT || ' records deleted from wd_ic_item_uda (where the parent record no longer exists in wd_ic_item).');
	  --

      DELETE wdpr.wd_ic_item_uda wiiu
			 WHERE NOT EXISTS (SELECT 1
							   FROM uda u
							   WHERE to_char(u.uda_id) = ltrim(wiiu.uda_id,'0'));
	  
      DBMS_OUTPUT.PUT_LINE(CHR(9) || SQL%ROWCOUNT || ' records deleted from wd_ic_item_uda (where uda does not exist).');


      --
      DELETE wdpr.wd_ic_order wio
       WHERE TRUNC(run_date) < &Vdt - TO_NUMBER(${days})
         AND status_flag = 'P';

      DBMS_OUTPUT.PUT_LINE(CHR(9) || SQL%ROWCOUNT || ' records deleted from wd_ic_order ('|| to_number(${days}) ||' days older than ' || &Vdt || ' with a status of ''P'').');
      --
      -- Order create records of a status of null; versus passed; occur when Items fail to be approved. 
      -- Users create the POs manually at that point and these null records are an issue as orders may get created 
      -- when the items are corrected/approved, but the user does not know. At this time, business is not able to 
      -- identify and use these "phantom" orders that may be generated; preferring to create them manually.
      -- Delete order records with a status of NULL that are older than the current VDate
      -- RM12184901/C58099
      --
      DELETE wdpr.wd_ic_order wio
       WHERE TRUNC(run_date) < &Vdt - 1
         AND status_flag IS NULL;

      DBMS_OUTPUT.PUT_LINE(CHR(9) || SQL%ROWCOUNT || ' records deleted from wd_ic_order (that are older than '|| &Vdt ||' with a status of NULL).');
      --
      DELETE wdpr.wd_ic_customer wic
       WHERE NOT EXISTS (SELECT 1
                           FROM wdpr.wd_ic_order wio
                          WHERE wio.temp_po_id = wic.temp_po_id);

      DBMS_OUTPUT.PUT_LINE(CHR(9) || SQL%ROWCOUNT || ' records deleted from wd_ic_customer (where the parent record no longer exists in wd_ic_order).');
      --
      -- Update  records in the WD_IC_ tables where the items have been corrected through the GUI...
      --
      UPDATE wdpr.wd_ic_item wii
         SET status_flag = 'P'
       WHERE EXISTS (SELECT 1
                       FROM item_master im
                      WHERE im.item = wii.item
                        AND im.status = 'A');

      DBMS_OUTPUT.PUT_LINE(CHR(9) || SQL%ROWCOUNT || ' records updated in wd_ic_item (items that have been corrected via the GUI).');
      --
      DELETE wdpr.wd_ic_item_err wiie
       WHERE EXISTS (SELECT 1
                           FROM wdpr.wd_ic_item wii
                          WHERE wii.temp_item_id = wiie.temp_item_id
                            AND wii.status_flag = 'P');

      DBMS_OUTPUT.PUT_LINE(CHR(9) || SQL%ROWCOUNT || ' records deleted from wd_ic_item_err (items that have been corrected via the GUI).');
      --
      -- Delete orphan records in the wd_ic_item_err table.  Due like to the user not using the automated process
      -- to correct the item create process 
      -- RM12184901/C58099
      --
      DELETE wdpr.wd_ic_item_err wiie
       WHERE NOT EXISTS (SELECT 1
                           FROM wdpr.wd_ic_item wii
                          WHERE wii.item = wiie.item);

      DBMS_OUTPUT.PUT_LINE(CHR(9) || SQL%ROWCOUNT || ' records deleted from wd_ic_item_err (where the parent record no longer exists in wd_ic_item).');
      --
      DELETE wdpr.wd_ic_error wie;
       -- VITTMSG --> Not sure about the where clause (deleting everything for now) -- uncomment below if req
       -- WHERE EXISTS (SELECT 1
       --                 FROM wdpr.wd_ic_item wii
       --                WHERE wii.ref_nbr = wie.ref_nbr
       --                  AND wii.temp_item_id = wie.temp_item_id);

      DBMS_OUTPUT.PUT_LINE(CHR(9) || SQL%ROWCOUNT || ' records deleted from wd_ic_item_err (where the parent record no longer exists in wd_ic_item).');
                           
                           
      COMMIT;
  END;
  /
     
  QUIT;
FINI
 )

} ## Purge()
  
  
WD_PreValidate()
{
   pType="${1}"
   let pThreadNo="${2}"
   let pLimit="${3}"

   $ORACLE_HOME/bin/sqlplus -s ${UP} <<-ENDSQL
     set echo off feedback off termout off verify off pages 0 lines 5000
     clear buffer;
     whenever sqlerror exit sql.sqlcode rollback
     whenever oserror exit SQL.OSCODE
     set serveroutput on size unlimited
     set time on

     var prog_status number
     exec :prog_status := 0;
     DECLARE
        L_Type              VARCHAR2(10) := '${pType}';
        L_Thread            NUMBER(8) := to_number(${pThreadNo});
        L_limit             NUMBER(8) := to_number(${pLimit});
        L_Num_Threads       NUMBER(8) := to_number(${NUM_THREADS});
        O_error_message     VARCHAR2(255);
        O_STATUS_CODE       VARCHAR2(255)          := NULL;
        L_CountRec          NUMBER := 0;
        L_program           VARCHAR2(64) := 'Pre-Validate WD_IC_ITEM/UDA';
        L_sysdate           DATE           := sysdate;
        ERROR_EXIT          EXCEPTION;
     BEGIN

       if L_Type = 'VAL_DUPS' then
          WDPR.WD_CREATE_ITEM_SQL.PREVALIDATE_DUP (O_error_message,
                                                   O_status_code
                                                  );

          if O_status_code not in ('S') then
             DBMS_OUTPUT.PUT_LINE('FAILURE while validating Dups: Error_Message: '|| O_error_message);
             RAISE ERROR_EXIT;
          else
             DBMS_OUTPUT.PUT_LINE('SUCCESS validating Dups: ' ||CHR(10));
          end if;

          WDPR.WD_CREATE_ITEM_SQL.PREVALIDATE_DIFFS (O_error_message,
                                                   O_status_code
					      );
          if O_status_code not in ('S') then
             DBMS_OUTPUT.PUT_LINE('FAILURE while validating Diffs: Error_Message: '|| O_error_message);
             RAISE ERROR_EXIT;
          else
             DBMS_OUTPUT.PUT_LINE('SUCCESS validating Dups: ' ||CHR(10));
          end if;
          --
       elsif L_Type = 'VAL_OTHER' then
          WDPR.WD_CREATE_ITEM_SQL.PREVALIDATE (O_error_message,
                                               O_status_code,
                                               L_Thread,
                                               L_limit,
                                               L_Num_Threads
                                              );

          if O_status_code not in ('S') then
             DBMS_OUTPUT.PUT_LINE('FAILURE for Thread-Nbr : '||L_Thread||CHR(10));
             DBMS_OUTPUT.PUT_LINE('O_error_message : '|| O_error_message);
             RAISE ERROR_EXIT;
          else
             DBMS_OUTPUT.PUT_LINE('SUCCESS for Thread-Nbr : '||L_Thread||CHR(10));
          end if;

       end if;

   COMMIT;

  EXCEPTION
     when ERROR_EXIT then
        dbms_output.put_line(SQLERRM || TO_CHAR(SQLCODE));
        dbms_output.put_line('O_error_message = ' || O_error_message);
        :prog_status := 1;
     when OTHERS then
        O_error_message := SQL_LIB.CREATE_MSG('PACKAGE_ERROR',
                                              SQLERRM,
                                              L_program,
                                              to_char(SQLCODE));
        dbms_output.put_line('O_error_message = ' || O_error_message);
        :prog_status := 1;

       -- API_LIBRARY.HANDLE_ERRORS(O_status_code,
       --                           O_error_message,
       --                           API_LIBRARY.FATAL_ERROR,
       --                           L_program);
  END;
  /

  EXIT :prog_status;

ENDSQL

} # End WD_PreValidate()
     
getRMSitemNum()
{
   pItemType=${1}
   pQty=${2}
   pExpDt=${3}

   ## CRTDT=$(date -d "+4 hour" "+%Y-%m-%dT%H:%M:%SZ")
   CRTDT=$(date -u "+%Y-%m-%dT%H:%M:%SZ")    ### expressed in UTC (GMT)
   CRTDT1=$(date -d "+4 hour +2 minute" "+%Y-%m-%dT%H:%M:%SZ")
   ## EXPDT=$(date -d "+246 minute" "+%Y-%m-%dT%H:%M:%SZ")
   EXPDT=$(date -u -d "+6 minute" "+%Y-%m-%dT%H:%M:%SZ")   ### added 6 minutes to GMT
   NONCE=$(echo -n "`date +%s%N`" | base64)   ## Generate in nano-seconds

curl -H 'SOAPACTION: "reserveItemNumber"' -X POST -H 'Content-type: text/xml;charset=UTF-8' \
     -d '<?xml version="1.0" encoding="UTF-8"?>
<soapenv:Envelope xmlns:soapenv="http://schemas.xmlsoap.org/soap/envelope/"
    xmlns:v1="http://www.oracle.com/retail/rms/integration/services/ItemManagementService/v1"
    xmlns:v11="http://www.oracle.com/retail/integration/base/bo/ItemNumCriVo/v1">
       <soapenv:Header xmlns:wsa="http://www.w3.org/2005/08/addressing"
              xmlns:wsrm="http://docs.oasis-open.org/ws-rx/wsrm/200702">
              <wsse:Security soapenv:mustUnderstand="1"
                     xmlns:wsse="http://docs.oasis-open.org/wss/2004/01/oasis-200401-wss-wssecurity-secext-1.0.xsd"
                     xmlns:wsu="http://docs.oasis-open.org/wss/2004/01/oasis-200401-wss-wssecurity-utility-1.0.xsd">
                     <wsu:Timestamp wsu:Id="TS-65553F84D6BFAFF738152105816869862">
                           <wsu:Created>'${CRTDT}'</wsu:Created>
                           <wsu:Expires>'${EXPDT}'</wsu:Expires>
                     </wsu:Timestamp>
                     <wsse:UsernameToken wsu:Id="UsernameToken-65553F84D6BFAFF738152105816869861">
                           <wsse:Username>rmswsuser</wsse:Username>
                           <wsse:Password Type="http://docs.oasis-open.org/wss/2004/01/oasis-200401-wss-username-token-profile-1.0#PasswordText">Ip@9WR8ony,jtO</wsse:Password>
                           <wsse:Nonce EncodingType="http://docs.oasis-open.org/wss/2004/01/oasis-200401-wss-soap-message-security-1.0#Base64Binary">'${NONCE}'</wsse:Nonce>
                           <wsu:Created>'${CRTDT}'</wsu:Created>
                     </wsse:UsernameToken>
              </wsse:Security>
              <wsrm:Sequence>
                     <wsrm:Identifier>env:Server</wsrm:Identifier>
                     <wsrm:MessageNumber>1</wsrm:MessageNumber>
              </wsrm:Sequence>
       </soapenv:Header>
       <soapenv:Body>
         <v1:reserveItemNumber>
         <!--Optional:-->
           <v11:ItemNumCriVo>
               <v11:item_number_type>'${pItemType}'</v11:item_number_type>
               <v11:quantity>'${pQty}'</v11:quantity>
               <v11:expiry_days>'${pExpDt}'</v11:expiry_days>
           </v11:ItemNumCriVo>
         </v1:reserveItemNumber>
       </soapenv:Body>
</soapenv:Envelope>' https://wdpr-prod5-mfcs-mas.oracleindustry.com/ItemManagementBean/ItemManagementService?WSDL | xmllint --format - \
| xmllint --xpath "//*[local-name()='item']/text()" -

  ERRCODE=$?
  if [ "${ERRCODE}" -ne 0 ]
  then
      echo "ERROR-CHECK_WEB_SERVICE"
  fi

  return  ${ERRCODE}

} ## end getRMSitemNum()


case ${option} in
       MERGE)
                 echo "MERGE external table to table..."

                 # Remove cntrl-M characters..
                 for fl in `ls -1 ${ICIN}/wd_ic_*.txt`
                 do
                    cat ${fl} | col -b | tee "${WD_INTERFACE_DATA}/`basename ${fl}`" > /dev/null
                 done
                 chmod 777 ${WD_INTERFACE_DATA}/wd_ic_*.txt 2> /dev/null

                 Merge WD_IC_ITEM >> ${LOG}
                 Merge WD_IC_ITEM_UDA >> ${LOG}
                 Merge WD_IC_ORDER >> ${LOG}
                 Merge WD_IC_CUSTOMER >> ${LOG}

                 MergeErr=`egrep -c "MERGE_FAILURE" ${LOG}`
                 if [[ ! "${MergeErr}" -eq 0 ]]
                 then
                    echo >> ${LOG}
                    echo "Merge Failed...please check log: ${LOG}"
                    exit 1
                 fi
                 ;;

   PREVALIDATE)
                 echo "Start PREVALIDATION of WD_IC_ITEM records....."
                 echo "Running Pre-validations...."

                 {
                    echo "Checking for Dups..."
                    WD_PreValidate "VAL_DUPS" 0 0
                    if [ $? == 0 ]
                    then
                       ## echo "`date +%Om-%Od-%Oy_%OH:%M:%S`: ${0} - WD_PreValidate()  Check Dups - Successful!!"
                       continue
                    else
                       echo "`date +%Om-%Od-%Oy_%OH:%M:%S`: ${0} - WD_PreValidate() Check Dups - Errors!!"
                       exit 1
                    fi
                 } 2>&1

                 let LoopIdx=1
                 while [[ "${LoopIdx}" -lt ${NUM_THREADS}+1 ]]
                 do
                     {
                       echo "WD-DEBUG::: `date +%Om-%Od-%Oy_%OH:%M:%S`: Launching WD_PreValidate check for thread = ${LoopIdx}"
                       WD_PreValidate "VAL_OTHER" ${LoopIdx} 100
                       if [ $? == 0 ]
                       then
                          ## echo "`date +%Om-%Od-%Oy_%OH:%M:%S`: ${0} - WD_PreValidate()  - Successful!!"
                          continue
                       else
                          echo "`date +%Om-%Od-%Oy_%OH:%M:%S`: ${0} - WD_PreValidate() - Errors!!"
                          exit 1
                       fi
                     } 2>&1 &

                     ## Increment loop index...
                     (( LoopIdx++ ))
                 done

                 wait
                 ;;

   GETRMSITEMNUM)
                 echo "Start GETRMSITEMNUM for successfully validated WD_IC_ITEM records....."
                 
                 ARCH="${3%/}"

                 ## Remove any forward slashes in string..
                 WD_INTERFACE_DATA="${WD_INTERFACE_DATA%/}"

                 ## Outfile for external table: WDPR.WD_IC_ITEM_XREF_EXT
                 OUTFILE="wd_ic_item_xref_ext.csv"

                 ## Move OUTFILE out of WD_INTERFACE_DATA, if found...
                 echo "WD-MSG::: Find [${WD_INTERFACE_DATA}/${OUTFILE}] and move them to ${ARCH} folder..."
                 find ${WD_INTERFACE_DATA} -name ${OUTFILE} | while read f; do mv ${f} ${ARCH}/`basename ${f}`."${DTT}"; done; 2>&1

		 ## CREATE EMPTY FILE IN CASE ITEM NUMBERS ARE PROVIDED
		 touch WD_INTERFACE_DATA/wd_ic_item_xref_ext.csv
		 chmod 777 WD_INTERFACE_DATA/wd_ic_item_xref_ext.csv

                 let p_howMany=1
                 let p_expDays=1
                 let fileCnt=0
                 pNOW=$(date '+%F %T')

                 echo "WD-MSG:::  `date +%Om-%Od-%Oy_%OH:%M:%S`: Fetch all eligible records.." >> ${LOG}
                 (
                    sqlplus -s $UP <<-FINITO
                      set echo off feedback off termout off verify off pages 0 lines 5000
                      whenever sqlerror exit sql.sqlcode
                      whenever oserror exit SQL.OSCODE

                      with wd as (
                                    SELECT ref_nbr, -- 5608 rows
                                           temp_item_id,
                                           NVL(row_1, '-999') row_1,
                                           parent_grp_cd,
                                           COUNT(*) OVER (PARTITION BY ref_nbr, parent_grp_cd) CountRec,
                                           ROW_NUMBER() OVER (PARTITION BY ref_nbr, parent_grp_cd ORDER BY ref_nbr, temp_item_id) Row_Num
                                      FROM wd_ic_item w
                                     WHERE NOT EXISTS (select 1
                                                         from wd_ic_item w1
                                                        where w1.ref_nbr = w.ref_nbr
                                                          and w1.preval_status <> 'P'
                                                          and rownum = 1
                                                      )
					AND (w.item <> w.temp_item_id or w.item is null)
                                     ORDER BY 1,2
                                 )
                      select *
                        from (
                                select ref_nbr,
                                       temp_item_id,
                                       row_1,
                                       parent_grp_cd,
                                       CountRec,
                                       Row_Num,
                                       'UPC-A' Item_num_type,
                                       'N' parent_ind
                                  from wd
                                 where wd.countrec = 1
                                UNION
                                 (
                                    select ref_nbr,
                                           temp_item_id,
                                           '0' row_1,
                                           parent_grp_cd,
                                           CountRec,
                                           Row_Num,
                                           'ITEM' Item_num_type,
                                           'Y' parent_ind
                                      from wd
                                     where wd.countrec > 1
                                                  and wd.row_num = 1
                                                  UNION
                                               select ref_nbr,
                                                      temp_item_id,
                                                      row_1,
                                                      parent_grp_cd,
                                                      CountRec,
                                                      Row_Num,
                                                      'UPC-A' Item_num_type,
                                                      'N' parent_ind
                                                 from wd
                                            where wd.countrec > 1
                                 )
                             );

                    QUIT;
FINITO
                 ) | while read p_refNo p_tempItemId p_row_1 p_parentGrpCd p_CountRec p_rowNum p_itemNumType p_parTran
                     do
                     {
                        ## Call reserveItemNumber web_service:
                        pNextItem=$( getRMSitemNum ${p_itemNumType} ${p_howMany} ${p_expDays} ) > /dev/null 2>&1
                        ## echo "WD-MSG:::: RMS Item No = [${pNextItem}]"

                        ## echo "`date +%Om-%Od-%Oy_%OH:%M:%S`: [${0}]:: ${p_refNo};;${p_tempItemId};;${p_row_1};;${p_parentGrpCd};;${p_CountRec};;${p_rowNum};;${p_itemNumType};;${pNextItem};;${p_parTran};;${pNOW};;"
                        if [[ -z "${pNextItem}"  || "${pNextItem}" == "ERROR-CHECK_WEB_SERVICE" ]]
                        then
                             echo "WD-ERR:::: No RMS Item-Number ==> [${pNextItem}], please check web-service"
                             exit 1
                        else
                             echo "${p_refNo};;${p_tempItemId};;${p_row_1};;${p_parentGrpCd};;${p_CountRec};;${p_rowNum};;${p_itemNumType};;${pNextItem};;${p_parTran};;${pNOW};;" >>${WD_INTERFACE_DATA}/${OUTFILE}
                        fi

                        (( fileCnt++ ))
                     }
                     done

                 ## Check if output-file has right number of lines...
                 if [ "${fileCnt}" -ne "`wc -l ${WD_INTERFACE_DATA}/${OUTFILE} |  awk '{print $1}'`" ]
                 then
                    echo "WD-MSG ::: file-size mismatch: Req item-count: ${fileCnt} : ${WD_INTERFACE_DATA}/${OUTFILE} file-size: `wc -l ${WD_INTERFACE_DATA}/${OUTFILE} |  awk '{print $1}'`"
                    exit 1
                 else
                    chmod 777 ${WD_INTERFACE_DATA}/${OUTFILE}
                 fi

		 FILE=${WD_INTERFACE_DATA}/${OUTFILE}
		 if [ -f $FILE ]; then

                 echo "WD-MSG:::: Update WDPR.WD_IC_ITEM with RMS item numbers...."
                 ## Update WDPR.WD_IC_ITEM with RMS-item-numbers:
                 {
                   sqlplus -s $UP <<-ENDSQL
                   SET HEADING OFF FEEDBACK OFF VERIFY OFF SHOWMODE OFF
                   SET PAGESIZE 0 LINESIZE 550 SQLPROMPT "" ECHO OFF TERMOUT OFF
                   WHENEVER SQLERROR EXIT SQL.SQLCODE rollback
                   WHENEVER OSERROR EXIT SQL.OSCODE rollback
                   var prog_status number
                   exec :prog_status := 0;
                   --		   
		   UPDATE WDPR.WD_IC_ITEM w
		   SET item_parent = (SELECT CASE WHEN w.parent_grp_cd = w.item_parent THEN w.item_parent 
                                   		  WHEN w.item = w.temp_item_id THEN NULL
		                             ELSE rp.rms_item END
                	       	      FROM WDPR.WD_IC_ITEM_XREF_EXT rp
		                      WHERE w.ref_nbr = rp.ref_nbr
                		        AND w.parent_grp_cd = rp.parent_grp_cd
		                        AND rp.row_1 = '0'
		                        AND rp.parent_ind = 'Y')
		   WHERE exists (SELECT 1
		                 FROM WDPR.WD_IC_ITEM_XREF_EXT re
			         WHERE re.ref_nbr = w.ref_nbr
		 	            AND re.temp_item_id = w.temp_item_id);                                
		   
            	   UPDATE WDPR.WD_IC_ITEM w
	           SET item = (SELECT a.rms_item
        	                FROM (SELECT rms_item, ROWNUM AS ITEM_ORDER 
                	              FROM (SELECT rms_item 
                        	            FROM WD_IC_ITEM_XREF_EXT 
                                	    WHERE PARENT_IND = 'N' 
                                    	    ORDER BY rms_item)) a
	                            JOIN (SELECT ref_nbr, temp_item_id, ROWNUM AS ISU_ORDER 
        	                          FROM (SELECT ref_nbr, temp_item_id 
                	                        FROM WD_IC_ITEM_XREF_EXT 
                        	                WHERE PARENT_IND = 'N'
                                	        ORDER BY ref_nbr, temp_item_id)) b ON a.ITEM_ORDER = b.ISU_ORDER
	                        WHERE  w.ref_nbr = b.ref_nbr
        		                AND w.temp_item_id = b.temp_item_id)
	            WHERE (w.item <> w.temp_item_id OR w.item IS NULL);  
	   	    COMMIT;

                  --- Sourabh Changes Starts
                  UPDATE wd_ic_item
                     SET item_parent = parent_grp_cd
                   WHERE parent_grp_cd like '1%'
                     AND item_parent is null;
                   --- Sourabh Changes Ends
        
        	    UPDATE WDPR.WD_IC_ORDER w
	            SET item = (SELECT ITEM
        	                FROM WD_IC_ITEM b
                	        WHERE  w.ref_nbr = b.ref_nbr
                        		AND w.temp_item_id = b.temp_item_id);
     		   COMMIT;
                   EXIT :prog_status
ENDSQL
                 }
fi
                 ksh_status=$?
                 echo "WD-MSG:::: `date +%Om-%Od-%Oy_%OH:%M:%S`: ${0} ==>> Finish"

                 if  [ "${ksh_status}" -ne 0 ] || [ "$ERRCODE" -ne 0 ]; then
                     echo "`date +%Om-%Od-%Oy_%OH:%M:%S`: ${0}  - ERROR in ${0} SCRIPT EXECUTION!!" >> ${LOG}
                     exit 1
                 else
                    echo "`date +%Om-%Od-%Oy_%OH:%M:%S`: ${0}  - ${0} SCRIPT EXECUTION SUCCESS!!!!" >> ${LOG}
                    exit
                 fi
                 ;;
      CREATE)
                 echo "Create Items..."
                 TemplKey="${3}"
                 TrgDir="${4}"

                  # Call CreateItem() proc in the background...
                  CreateItem "${TemplKey}" "${TrgDir}"  # 2>&1
                  if [ $? -ne 0 ]
                  then
                     echo "`date +%Om-%Od-%Oy_%OH:%M:%S`: ${0}  - ERROR in ${0} CreateItem()"  >> ${LOG}
                     exit 1
                  fi
                 ;;

      REPORT)
                 echo "Sending Report of this run....">> ${LOG}

                 REPFILEITEM="${ICOUT}/wd_ic_item_create.csv"
                 echo "REPFILEITEM=${REPFILEITEM}"
                 touch ${REPFILEITEM}
                 chmod 777 ${REPFILEITEM}

                 REPFILEORDER="${ICOUT}/wd_ic_order_create.csv"
                 echo "REPFILEORDER=${REPFILEORDER}"
                 touch ${REPFILEORDER}
                 chmod 777 ${REPFILEORDER}

                 Report "ITEM" >> ${LOG}
                 Report "ORDER" >> ${LOG}

# Report_on_discarded_records
# Since we have added a condition to not load any wd_ic_item_ext records when the inner_pack_qty equals zero,
# we need to attach any records that were not loaded to the report with a "INVALID INNER_PACK QTY" error message
attach_discarded_records "ITEM" >> ${LOG}
                 ;;

     ARCHIVE)
                 echo "Archiving file ${2} to dir ${4}....">> ${LOG}
                 FileNm="${2}"
                 SrcDir="${3}"
                 TrgDir="${4}"

                 find ${SrcDir} -name ${FileNm} | while read f; do mv ${f} ${TrgDir}/`basename ${f}`."${DTT}"; done; 2>&1
                 if [ $? == 0 ]
                 then
                    echo "Archiving file to dir....successful">> ${LOG}
                 fi
                 ;;

       PURGE)
                 echo "Purging data....start">> ${LOG}
                 Purge "${3}" >> ${LOG}
                 if [ $? == 0 ]
                 then
                    echo "Purging data....successful">> ${LOG}
                 fi
                 ;;

           *)
                echo -e ${USAGE}
                exit
                ;;

esac

wait

# Write error message to Log file....
echo >> ${LOG}
if [ -f ${ERR}/thread_* ]
then
   for F in `ls -1 ${ERR}/thread_*`
   do
   (
       while read errMsg
       do
           echo $errMsg  >> ${LOG}  ### Write this message to ${LogFile}
       done<${F}
   )
   done

   ## Remove thread files...
   find ${ERR} -name "thread_*" -exec rm {} \;
fi
echo >> ${LOG}

echo "End ${0}: ${option}  `date`" >> ${LOG}
date

echo "log file located here:" ${LOG}

return $?
