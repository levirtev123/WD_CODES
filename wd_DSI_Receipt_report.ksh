#!/bin/ksh
#===========================================================================================================
#
#  Script name:  wd_DSI_Receipt_report.ksh
#  Created by:   Brian Kimbel, based upon original script by Brian Stewart
#  Date Created: 2018-DEC-04
#  
#  Purpose:		This script creates a report that is emailed to MSAs so that the receipts can be validated
#
#              The flow of the process is to run wd_DSI_Receipt.ksh, then wd_DSI_SIM_AutoRcv.ksh, then wd_DSI_Receipt_report.ksh
#  
#  Usage:		wd_DSI_Receipt_report.ksh OUTFILEPATH
#
#  Example:
#   OUTFILEPATH="/opt/apps/datastg/LATEST/interfaces/outbound/email/wd_DSI_Receipt_<datetime>.csv"
#
#  Revision History:
#    2018-DEC-04 - Brian Kimbel
#                 
# ===========================================================================================================

if [ $# -lt 1 ]; then
	echo Usage: wd_DSI_Receipt_report.ksh OUTFILEPATH
   echo Example:
   echo OUTFILEPATH="/opt/apps/datastg/LATEST/interfaces/outbound/email/wd_DSI_Receipt_<datetime>.csv"
	exit 1
fi

OUTFILEPATH=$1

# Log file...
LOG="$MMHOME/log/wd_DSI_SIM_rcv_`date '+%Y%m%d'.log"
LOG="$MMHOME/log/wd_DSI_SIM_rcv_`date '+%Y%m%d'.log"
echo "Start ${0} `date`" | tee -a ${LOG}

touch ${OUTFILEPATH}                                                        ## initialize the output report file as empty

err=0

sqlplus -s ${UP} << EOF3 >$OUTFILEPATH

whenever sqlerror exit 1

set echo off feedback off verify off termout off lines 1000 pages 0 serveroutput on

SELECT ',' || ',' || ',' || ',' || ',' || ',' || '>>>>>>>' || ',' || 'ASN/BOL SUMMARY TO DATE' || ',' || '<<<<<<<' || ',' || ',' || ',' FROM dual;
SELECT ',' || ',' || ',' || ',' || ',' || ',' || '>>>>>>>' || ',' || 'ASN/BOL SUMMARY TO DATE' || ',' || '<<<<<<<' || ',' || ',' || ',' FROM dual;
SELECT ',' || ',' || ',' || ',' || ',' || ',' || '>>>>>>>' || ',' || 'ASN/BOL SUMMARY TO DATE' || ',' || '<<<<<<<' || ',' || ',' || ',' FROM dual;
SELECT ',' || ',' || ',' || ',' || ',' || ',' || '>>>>>>>' || ',' || 'ASN/BOL SUMMARY TO DATE' || ',' || '<<<<<<<' || ',' || ',' || ',' FROM dual;
SELECT ',' || ',' || ',' || ',' || ',' || ',' || '>>>>>>>' || ',' || 'ASN/BOL SUMMARY TO DATE' || ',' || '<<<<<<<' || ',' || ',' || ',' FROM dual;

SELECT ',' || ',' || ',' || ',' || 'ASN/BOL NO' || ',' || ',' || ',' || ',' || 'TOTAL IP QTY RECEIVED' || ',' || 'TOTAL QTY EXPECTED' || ',' || ',' FROM dual;

SELECT ',' || ',' || ',' || ',' || '''' || dv.asn || ',' || ',' || ',' || ',' || dv.tot_ip_qty_received || ',' || dv.tot_qty_expected || ',' || ','
  FROM (SELECT ev.asn asn
              ,ev.qty_received tot_ip_qty_received
              ,sv.qty_expected tot_qty_expected
          FROM (SELECT LTRIM(RTRIM(REGEXP_REPLACE(et.asn, '[^ -~]', ''))) asn
                      ,sum(et.qty_received) qty_received
                  FROM wd_dsi_receipt_all_ext_tab et
              GROUP BY LTRIM(RTRIM(REGEXP_REPLACE(et.asn, '[^ -~]', '')))) ev
              ,(SELECT sh.asn_id asn
                      ,sum(si.quantity_expected) qty_expected
                  FROM tsf_delv sh
                  JOIN tsf_delv_line_item si ON (si.tsf_delv_id = sh.id)
              GROUP BY sh.asn_id
             UNION ALL
                SELECT sh.asn_id asn
                      ,sum(si.quantity_expected) qty_expected
                  FROM dsd sh
                  JOIN dsd_line_item si ON (si.dsd_id = sh.id)
              GROUP BY sh.asn_id) sv
         WHERE sv.asn = ev.asn
      ORDER BY ev.asn) dv
;

SELECT ',' || ',' || ',' || ',' || ',' || ',' || '>>>>>>>' || ',' || 'CARTON/CONTAINER DETAIL' || ',' || '<<<<<<<' || ',' || ',' || ',' FROM dual;
SELECT ',' || ',' || ',' || ',' || ',' || ',' || '>>>>>>>' || ',' || 'CARTON/CONTAINER DETAIL' || ',' || '<<<<<<<' || ',' || ',' || ',' FROM dual;
SELECT ',' || ',' || ',' || ',' || ',' || ',' || '>>>>>>>' || ',' || 'CARTON/CONTAINER DETAIL' || ',' || '<<<<<<<' || ',' || ',' || ',' FROM dual;
SELECT ',' || ',' || ',' || ',' || ',' || ',' || '>>>>>>>' || ',' || 'CARTON/CONTAINER DETAIL' || ',' || '<<<<<<<' || ',' || ',' || ',' FROM dual;
SELECT ',' || ',' || ',' || ',' || ',' || ',' || '>>>>>>>' || ',' || 'CARTON/CONTAINER DETAIL' || ',' || '<<<<<<<' || ',' || ',' || ',' FROM dual;

SELECT ',' || ',' || ',' || ',' || ',' || ',' || '>>>>>>>' || ',' || 'WAREHOUSE RECEIVING' || ',' || '<<<<<<<' || ',' || ',' || ',' FROM dual;
SELECT ',' || ',' || ',' || ',' || ',' || ',' || '>>>>>>>' || ',' || 'CARTON/CONTAINER DETAIL' || ',' || '<<<<<<<' || ',' || ',' || ',' FROM dual;
SELECT 'IP PROCESS_DATE' || ',' || 'DISTRO' || ',' || 'ASN/BOL NO' || ',' || 'ITEM' || ',' || 'CARTON/CONTAINER SIM ID' || ',' || 'CARTON/CONTAINER' || ',' || 'SIM SHIPMENT NO' || ',' || 'QUANTITY EXPECTED' || ',' || 'QUANTITY RECEIVED' || ',' || 'REMAINING' || ',' || 'SHIPMENT EXPECTED' || ',' || 'ASN RECEIPT QTY' FROM dual;

SELECT ip_date           || ',' || distro || ',' ||    asn || ',' ||          item || ',' ||   tsf_delv_carton_id || ',' ||        container || ',' ||          sim_shipment || ',' ||      qty_expect || ',' ||          qty_rcvd || ',' ||            remaining || ',' ||   shipment_expected || ',' ||   asn_receipt_qty FROM
(  SELECT TO_CHAR(rct.ip_process_date, 'DD-MON-YY') ip_date,
          '''' || tsf.external_id distro,
          '''' || td.asn_id asn,
          '''' || tdli.item_id item,
          '''' || tdli.tsf_delv_carton_id tsf_delv_carton_id,
          '''' || tdc.external_id container,
          '''' || tdli.tsf_delv_id sim_shipment,
          rct.carton_receipt_qty,
          tdli.quantity_expected qty_expect,
          tdli.quantity_received qty_rcvd,
          rct.remaining,
          SUM(tdli.quantity_expected) OVER (PARTITION BY tdli.tsf_delv_id, tdli.item_id) shipment_expected,
          rct.asn_receipt_qty
     FROM wd_ecom_tsf_receipt rct
     JOIN tsf_delv td ON (rct.asn_id = td.asn_id)
     JOIN tsf_delv_line_item tdli ON (td.id = tdli.tsf_delv_id AND rct.tsf_delv_id = tdli.tsf_delv_id AND rct.tsf_delv_line_item_id = tdli.id AND rct.tsf_delv_carton_id = tdli.tsf_delv_carton_id AND rct.item = tdli.item_id)
     JOIN tsf_delv_carton tdc ON (tdc.id = tdli.tsf_delv_carton_id AND tdc.tsf_delv_id = tdli.tsf_delv_id)
     JOIN tsf ON (tsf.id = tdli.document_id)
--LEFT JOIN wdpr.WD_DSI_RECEIPT_EXT_TAB wd ON (LTRIM(RTRIM(REGEXP_REPLACE(wd.asn, '[^ -~]', ''))) = td.asn_id AND LTRIM(RTRIM(REGEXP_REPLACE(wd.item, '[^ -~]', ''))) = tdli.item_id)
    WHERE TO_CHAR(rct.receipt_date, 'YYYYMMDDHH24MISS') = (SELECT code_desc FROM wd_code_detail WHERE code_type = 'ECOM' and code = 'RECEIPTDATE')
 ORDER BY rct.ip_process_date, tdli.item_id, tdli.tsf_delv_carton_id, rct.create_timestamp)
/

SELECT ',' || ',' || ',' || ',' || ',' || ',' || '>>>>>>>' || ',' || 'VENDOR RECEIVING' || ',' || '<<<<<<<' || ',' || ',' || ',' FROM dual;
SELECT ',' || ',' || ',' || ',' || ',' || ',' || '>>>>>>>' || ',' || 'CARTON/CONTAINER DETAIL' || ',' || '<<<<<<<' || ',' || ',' || ',' FROM dual;

SELECT 'IP PROCESS_DATE' || ',' || 'ASN/BOL NO' || ',' || 'ITEM' || ',' || 'CARTON/CONTAINER' || ',' || 'ORDER NUMBER' || ',' || 'SIM SHIPMENT NO' || ',' || 'CARTON/CONTAINER SIM ID' || ',' || 'QUANTITY EXPECTED' || ',' || 'QUANTITY RECEIVED' || ',' || 'SHIPMENT EXPECTED' || ',' || 'ASN RECEIPT QTY' FROM dual;

SELECT ip_date           || ',' || asn || ',' ||           item || ',' ||   container || ',' ||          order_no || ',' ||       sim_shipment || ',' ||      dsd_carton_id || ',' ||             qty_expect || ',' ||          qty_rcvd || ',' ||            shipment_expected || ',' ||   asn_receipt_qty FROM
(  SELECT TO_CHAR(rct.ip_process_date, 'DD-MON-YY') ip_date,
          '''' || dsd.asn_id asn,
          '''' || dli.item_id item,
          '''' || dc.external_id container,
          '''' || dli.purchase_order_ext_id order_no,
          '''' || dli.dsd_id sim_shipment,
          '''' || dli.dsd_carton_id dsd_carton_id,
          dli.quantity_received qty_rcvd,
          dli.quantity_expected qty_expect,
          SUM(dli.quantity_expected) OVER (PARTITION BY dli.dsd_id, dli.item_id) shipment_expected,
          rct.asn_receipt_qty
     FROM wd_ecom_dsd_receipt rct
     JOIN dsd ON (rct.asn_id = dsd.asn_id)
     JOIN dsd_line_item dli ON (dsd.id = dli.dsd_id AND rct.item = dli.item_id AND rct.dsd_id = dli.dsd_id AND rct.dsd_line_item_id = dli.id AND rct.dsd_carton_id = dli.dsd_carton_id)
     JOIN dsd_carton dc ON (dc.id = dli.dsd_carton_id AND dc.dsd_id = dli.dsd_id)
--LEFT JOIN wdpr.WD_DSI_RECEIPT_EXT_TAB wd ON (LTRIM(RTRIM(REGEXP_REPLACE(wd.asn, '[^ -~]', ''))) = dsd.asn_id AND LTRIM(RTRIM(REGEXP_REPLACE(wd.item, '[^ -~]', ''))) = dli.item_id)
    WHERE TO_CHAR(rct.receipt_date, 'YYYYMMDDHH24MISS') = (SELECT code_desc FROM wd_code_detail WHERE code_type = 'ECOM' and code = 'RECEIPTDATE')
 ORDER BY rct.ip_process_date, dli.item_id, dli.dsd_carton_id, rct.create_timestamp)
/

SELECT ',' || ',' || ',' || ',' || ',' || ',' || '>>>>>>>' || ',' || '!!! ADDL RCPT ITEMS FOR COMPLETED SHIPMENTS !!!' || ',' || '<<<<<<<' || ',' || ',' || ',' FROM dual;
SELECT ',' || ',' || ',' || ',' || ',' || ',' || '>>>>>>>' || ',' || '!!! ADDL RCPT ITEMS FOR COMPLETED SHIPMENTS !!!' || ',' || '<<<<<<<' || ',' || ',' || ',' FROM dual;
SELECT ',' || ',' || ',' || ',' || ',' || ',' || '>>>>>>>' || ',' || '!!! ADDL RCPT ITEMS FOR COMPLETED SHIPMENTS !!!' || ',' || '<<<<<<<' || ',' || ',' || ',' FROM dual;
SELECT ',' || ',' || ',' || ',' || ',' || ',' || '>>>>>>>' || ',' || '!!! ADDL RCPT ITEMS FOR COMPLETED SHIPMENTS !!!' || ',' || '<<<<<<<' || ',' || ',' || ',' FROM dual;
SELECT ',' || ',' || ',' || ',' || ',' || ',' || '>>>>>>>' || ',' || '!!! ADDL RCPT ITEMS FOR COMPLETED SHIPMENTS !!!' || ',' || '<<<<<<<' || ',' || ',' || ',' FROM dual;

SELECT ',' || ',' || ',' || ',' || 'ASN/BOL NO' || ',' || ',' || 'ITEM' || ',' || ',' || 'IP QTY RECEIVED' || ',' || ',' || ',' || ',' || ',' FROM dual;

SELECT ',' || ',' || ',' || ',' || '''' || ev.asn || ',' || ',' || '''' || ev.item || ',' || ',' || ev.qty_received || ',' || ',' || ',' || ',' || ','
  FROM (SELECT LTRIM(RTRIM(REGEXP_REPLACE(et.asn, '[^ -~]', ''))) asn
              ,LTRIM(RTRIM(REGEXP_REPLACE(et.item, '[^ -~]', ''))) item
              ,LTRIM(RTRIM(REGEXP_REPLACE(et.qty_received, '[^ -~]', ''))) qty_received
          FROM wd_dsi_receipt_ext_tab et) ev
 WHERE ev.asn NOT IN (SELECT TRIM(sh.asn_id)
                        FROM tsf_delv sh
                       WHERE sh.store_id IN (SELECT location FROM loc_list_detail CROSS JOIN wd_sdp_system_options WHERE loc_list = tds_loc_list)
                         AND sh.asn_id IS NOT NULL
                   UNION ALL
                      SELECT TRIM(sh.asn_id)
                        FROM dsd sh
                       WHERE sh.store_id IN (SELECT location FROM loc_list_detail CROSS JOIN wd_sdp_system_options WHERE loc_list = tds_loc_list)
                         AND sh.asn_id IS NOT NULL )
ORDER BY ev.asn, ev.item
;

EOF3

echo "End ${0} `date`" | tee -a ${LOG}
exit $err
