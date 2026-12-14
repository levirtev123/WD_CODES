#!/bin/ksh
trap "kill -15 0; exit 15" 1 2 3 15

######################################################################################################################################
###
###  Name        : wd_DSI_SIM_AutoRcv.ksh
###  Author      : Vittal Setlur
###  Date        : 12 December, 2011
###  Description : This script reads materialized view "WD_MV_DSI_RCPT" and performs auto-SIM/RMS receiving.
###                This script does the following:
###                    TOUCH   : Creates a file: /u02/interfaces/external/data/wd_DSI_ASN_done.dat - used during restart 
###                    RECEIVE : Uses WD_DSI_RECEIPT_EXT_TAB table as driver to process ASN receipts in SIM and RMS. Logical UOW is an ASN for this process.
###
### Revision History:
###                    01-MAR-12 - Removed Materialized viiew refresh in RECEIVE, since "wd_DSI_Receipt.ksh" was doing it...
###                    20-APR-12 - Added a condition to only select from external table where ASN is not CLOSED
###                                (and rs.complete_date IS NULL)
### Brian Kimbel     26-APR-2018 - update for cloud. SIM tables shange from rk_ to dsd, dsd_line_item, tsf_delv, tsf_delv_line_item,
###                                re-write wd_auto_rcv_sql plsql package to use SIM APIs
######################################################################################################################################

date

PROGRAM=`basename $0`
USAGE="\n
         ##################################################################\n
         USAGE:             \n\n
              For TOUCH: \n
              ==========  \n
                       $PROGRAM <option>  \n
                         option           = TOUCH       \n\n
              For RECEIVE: \n
              ==========  \n
                       $PROGRAM <option> <connect> <# parallel threads> \n
                         option           = RECEIVE       \n
                         connect          = user/pass@db \n\n
         ##################################################################\n"


# Option RECEIVE or ARCHIVE
option="${1}"
WDPR="${2}"

## Get external work directory path...
(
 sqlplus -s ${UP} <<-ENDSQL
 SET HEADING OFF FEEDBACK OFF VERIFY OFF SHOWMODE OFF
 SET PAGESIZE 0 LINESIZE 550 SQLPROMPT "" ECHO OFF TERMOUT OFF
 select directory_path from dba_directories where directory_name = 'WD_INTERFACE_WORK';
 QUIT;
ENDSQL
) | read WORK
# Ext dir...
ASNDONE="${WORK}/wd_DSI_ASN_done.dat"


# Log file...
log_date=$(date +"%Y%m%d")
#LOG="$MMHOME/log/wd_DSI_SIM_rcv_`date '+%Y%m%d'.log"
LOG="$MMHOME/log/wd_DSI_SIM_rcv_$log_date.log"
echo "Start ${0}: ${option}  `date`" | tee -a ${LOG}

AutoReceive()
{
 (
  $ORACLE_HOME/bin/sqlplus -s ${UP} <<-FINI
  set echo off feedback off termout off verify off pages 0 lines 5000
  clear buffer;
  set serveroutput on size 500000
  -- whenever sqlerror exit 1
  var status number
  -- AutoReceive ${l_store} ${l_ship} ${l_doc_id} ${l_item} ${l_tot_rcvd}
  --               1          2         3           4         5
   DECLARE
      O_error_message  RTK_ERRORS.RTK_TEXT%TYPE;
      L_program        varchar2(64) := 'Anon Block - Receive';
      L_store          VARCHAR2(10) := '${1}';
      L_ship           VARCHAR2(12) := '${2}';
      L_document_id    VARCHAR2(15) := '${3}';
      L_item           VARCHAR2(25) := '${4}';
      L_tot_rcvd       NUMBER(20,4) :=  ${5};
      PROGRAM_ERROR    EXCEPTION;
   BEGIN
      if TO_NUMBER(L_document_id) = 0 then
         if wd_dsi_auto_rcv_sql.auto_rcv_po(O_error_message,
                                            L_store,
                                            L_ship,
                                            L_item,
                                            L_tot_rcvd) = FALSE then
            dbms_output.put_line('wd_auto_rcv_sql.auto_rcv_po - O_error_message: '|| O_error_message);
            raise PROGRAM_ERROR;
         end if;
      else
         if wd_dsi_auto_rcv_sql.auto_rcv_distro(O_error_message,
                                                L_store,
                                                L_ship,
                                                L_document_id,
                                                L_item,
                                                L_tot_rcvd) = FALSE then
            dbms_output.put_line('wd_auto_rcv_sql.auto_rcv_distro - O_error_message: '|| O_error_message);
            raise PROGRAM_ERROR;
         end if;
      end if;

      COMMIT; 
      :status := 0;
      dbms_output.put_line('SUCCESS!!');

   EXCEPTION
      WHEN PROGRAM_ERROR then
         O_error_message := SQL_LIB.CREATE_MSG('PACKAGE_ERROR',
                                               SQLERRM,
                                               L_program,
                                               to_char(SQLCODE));
         :status := 1;
         dbms_output.put_line('DEBUG: Exception - Prog error - O_error_message : '||O_error_message);
         ROLLBACK;
      WHEN OTHERS then
         O_error_message := SQL_LIB.CREATE_MSG('PACKAGE_ERROR',
                                               SQLERRM,
                                               L_program,
                                               to_char(SQLCODE));
         :status := 1;
         dbms_output.put_line('DEBUG: Exception - Others - O_error_message : '||O_error_message);
         ROLLBACK;
   END;
/

EXIT :status

FINI
)

} # end AutoReceive()

CrtASNfile()
{
   rm -f ${ASNDONE}
   touch ${ASNDONE} 2>&1
   chmod 777 ${ASNDONE}
}

case ${option} in
       TOUCH)
                 echo "Creating ${ASNDONE} file..." | tee -a ${LOG}
                 CrtASNfile
                 if [ $? == 0 ]
                 then
                    echo "File ${ASNDONE} created successfully.." | tee -a ${LOG}
                 else
                    echo "File ${ASNDONE} not created successfully.." | tee -a ${LOG}
                    exit 1
                 fi
                 ;;
     RECEIVE)
                 echo "Start Receive process in SIM..." | tee -a ${LOG}
                 (
                   $ORACLE_HOME/bin/sqlplus -s ${UP} <<-FINITO
                      set echo off feedback off termout off verify off pages 0 lines 5000
                      set serveroutput on size 500000
                      select sim.store,            -- l_store
                             sim.shipment_id,      -- l_ship
                             sim.document_id,      -- l_doc_id (transfer number for WHD)
                             sim.item_id,          -- l_item
                             ext.tot_qty_rcvd,     -- l_tot_rcvd
                             sim.asn_id            -- l_asn_id
                        from
                             (SELECT store_id store,
                                     shipment_id,
                                     asn_id,
                                     asn_type,
                                     document_id,
                                     item_id,
                                     SUM(quantity_received) tot_qty_rcvd
                                FROM 
                                     (SELECT rs.store_id,
                                             rs.id shipment_id,
                                             rs.asn_id,
                                             'WHD' asn_type,
                                             rsi.document_id,
                                             rsi.item_id,
                                             rsi.quantity_received
                                        FROM tsf_delv rs
                                        JOIN tsf_delv_line_item rsi
                                          ON (    rs.id = rsi.tsf_delv_id
                                              AND rs.store_id IN (SELECT location FROM loc_list_detail CROSS JOIN wd_sdp_system_options WHERE loc_list = tds_loc_list)
                                              AND rs.status IN (0, 1) )
                                   UNION ALL
                                      SELECT rs.store_id,
                                             rs.id shipment,
                                             rs.asn_id asn_id,
                                             'DSD' asn_type,
                                             0 document_id,
                                             rsi.item_id,
                                             rsi.quantity_received
                                        FROM dsd rs
                                        JOIN dsd_line_item rsi
                                          ON (    rs.id = rsi.dsd_id
                                              AND rs.store_id IN (SELECT location FROM loc_list_detail CROSS JOIN wd_sdp_system_options WHERE loc_list = tds_loc_list)
                                              AND rs.status IN (0, 1) ) )
                            GROUP BY store_id,
                                     shipment_id,
                                     asn_id,
                                     asn_type,
                                     document_id,
                                     item_id ) sim
                        JOIN 
                             (SELECT LTRIM(RTRIM(REGEXP_REPLACE(asn, '[^ -~]', ''))) asn_id,
                                     LTRIM(RTRIM(REGEXP_REPLACE(item, '[^ -~]', ''))) item_id,
                                     SUM(TO_NUMBER(qty_received)) tot_qty_rcvd
                                FROM wd_dsi_receipt_ext_tab
                            GROUP BY LTRIM(RTRIM(REGEXP_REPLACE(asn, '[^ -~]', ''))),
                                     LTRIM(RTRIM(REGEXP_REPLACE(item, '[^ -~]', ''))) ) ext 
                          ON (sim.asn_id = ext.asn_id AND sim.item_id = ext.item_id);
FINITO
                 ) | while read l_store l_ship l_doc_id l_item l_tot_rcvd l_asn
                 do
                 {
                    # Check if ASN has alread been processed in this run....
                    echo "DEBUG: data: Store [$l_store] Shipment [$l_ship] TSF [$l_doc_id] Item [$l_item] Received [$l_tot_rcvd] ASN ID [$l_asn]" | tee -a ${LOG}
                    FtpError=`egrep -ic "No such file or directory|not found" ${LOG}` 2>&1
#                    ASNexist=`egrep -ic "${l_asn}~${l_item}" ${ASNDONE}` 2>&1
#                    if [[ ${ASNexist} -eq 0 ]]
#                    then
                       AutoReceive ${l_store} ${l_ship} ${l_doc_id} ${l_item} ${l_tot_rcvd} ${l_asn} | tee -a ${LOG}
                       if [ $? == 0 ]
                       then
                          echo "RECEIVE successful for ASN: ${l_asn}"
                          echo "${l_asn}~${l_item}" >> ${ASNDONE} 2>&1
                       else
                          echo "RECEIVE failed...check ${LOG} for errors..."
                          exit 1
                       fi
 #                   fi
                 }
                 done
                 ;;
           *)
                echo -e ${USAGE}
                exit
                ;;

esac

wait                 

echo "End ${0}: ${option}  `date`" | tee -a ${LOG}
echo | tee -a ${LOG}
date
