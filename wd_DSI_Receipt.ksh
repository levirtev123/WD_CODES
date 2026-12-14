#!/bin/ksh
#===========================================================================================================
#
#  Script name:  wd_DSI_Receipt.ksh
#  Created by:   Brian Stewart
#  Date Created: 12/01/2011
#  
#  Purpose:		This script copies each DSI Inbound Receipt ("ASN") Interface File to the designated External Table and creates a Receipt Report.
#              It validates the ASNs by cross-referencing them to ASNs in the SIM tables DSD and TSF_DELV. The full set of ASNs from the file
#              remains in the file wd_dsi_receipt.csv, linked to the table WD_DSI_RECEIPT_EXT_TAB. The validated ASNs are moved to the file
#              wd_dsi_receipt_all.csv, which is, linked to the table WD_DSI_RECEIPT_ALL_EXT_TAB, which is used by wd_DSI_SIM_AutoRcv.ksh to
#              perform the receipts.
#  
#  Usage:		wd_DSI_Receipt.ksh INDIR EXTTABDIR EXTTABFILE OUTFILEPATH ARCHDIR FILEPREFIX EXTTABFILE2
#
#  Example:
#   INDIR="/opt/apps/datastg/LATEST/interfaces/inbound/dsi"
#   EXTTABDIR="/opt/apps/datastg/LATEST/interfaces/external/data"
#   EXTTABFILE="wd_dsi_receipt.csv"
#   OUTFILEPATH="/opt/apps/datastg/LATEST/interfaces/outbound/email/wd_DSI_Receipt_<datetime>.csv"
#   ARCHDIR="/opt/apps/datastg/LATEST/interfaces/inbound/archive/dsi"
#   FILEPREFIX="SIMBAASN"
#   EXTTABFILE2="wd_dsi_receipt_all.csv"
#
#  Revision History:
#    9/26/2012 - Brian Stewart - Added rebuild of 2nd external table, changed Addl Rcpt Report SQL to include purged SIM shipments
#    4/25/2018 - Brian Kimbel - updated for v16, changed SIM tables to new versions, now accessed via synonyms so DB Link no longer needed as parameter
# ===========================================================================================================

if [ $# -lt 7 ]; then
	echo Usage: wd_DSI_Receipt.ksh INDIR EXTTABDIR EXTTABFILE OUTFILEPATH ARCHDIR FILEPREFIX EXTTABFILE2
   echo Example:
   echo INDIR="/opt/apps/datastg/LATEST/interfaces/inbound/dsi"
   echo EXTTABDIR="/opt/apps/datastg/LATEST/interfaces/external/data"
   echo EXTTABFILE="wd_dsi_receipt.csv"
   echo OUTFILEPATH="/opt/apps/datastg/LATEST/interfaces/outbound/email/wd_DSI_Receipt_<datetime>.csv"
   echo ARCHDIR="/opt/apps/datastg/LATEST/interfaces/inbound/archive/dsi"
   echo FILEPREFIX="SIMBAASN"
   echo EXTTABFILE2="wd_dsi_receipt_all.csv"
	exit 1
fi

INDIR=$1
EXTTABDIR=$2
EXTTABFILE=$3
OUTFILEPATH=$4
ARCHDIR=$5
FILEPREFIX=$6
EXTTABFILE2=$7
SIMDBLINK=$8    # no longer needed

touch ${OUTFILEPATH}                                                        ## initialize the output report file as empty

err=0

echo Copying $EXTTABDIR/${EXTTABFILE2} to ${ARCHDIR}                        ## copy the 2nd external table file to the archive directory with a timestamp
cp $EXTTABDIR/${EXTTABFILE2} ${ARCHDIR}/${EXTTABFILE2}.`date +"%Y%m%d%H%M%S"`
err=$?
if [ $err -ne 0 ]; then
   echo =====================================================================
   echo Copy failed - error code = $err
   echo =====================================================================
   exit 1
fi

fCount=`ls -1 ${INDIR} 2>/dev/null | egrep "^${FILEPREFIX}*" | wc -l`	    ## check to see if there are input files to process

if [ ${fCount} -eq 0 ]
then
    echo NO ${FILEPREFIX} FILES TO PROCESS                                  ## no files to process - but continue through script to generate report
else
    cp ${OUTFILEPATH} $EXTTABDIR/${EXTTABFILE}                              ## copy the empty output report file to the external table file to clear it out

    for filename in `ls -1 ${INDIR} 2>/dev/null | egrep "^${FILEPREFIX}*"`  ## loop through each input file with FILEPREFIX in its name
    do
        echo Concatentating $INDIR/${filename} to $EXTTABDIR/${EXTTABFILE}  ## concatentate each input file into the external table file
        cat $INDIR/${filename} >> $EXTTABDIR/${EXTTABFILE}
        err=$?
        if [ $err -ne 0 ]; then
            echo =====================================================================
    	    echo Concatenating files failed - error code = $err
    	    echo =====================================================================
    	    exit 1
        fi

        echo Concatentating $INDIR/${filename} to $EXTTABDIR/${EXTTABFILE2} ## concatenate each input file into the 2nd external table file
        cat $INDIR/${filename} >> $EXTTABDIR/${EXTTABFILE2}
        err=$?
        if [ $err -ne 0 ]; then
            echo =====================================================================
     	    echo Concatenating files failed - error code = $err
     	    echo =====================================================================
     	    exit 1
        fi
   
        echo Moving $INDIR/${filename} to ${ARCHDIR}                        ## move each input file to the archive directory
        mv $INDIR/${filename} ${ARCHDIR}/${filename}
        err=$?
        if [ $err -ne 0 ]; then
            echo =====================================================================
    	    echo Moving files failed - error code = $err
    	    echo =====================================================================
    	    exit 1
        fi
    done
fi


touch $EXTTABDIR/${EXTTABFILE2}.temp                                        ## initialize the temporary 2nd external table file as empty

sqlplus -s ${UP} << EOF1 >$EXTTABDIR/${EXTTABFILE2}.temp

whenever sqlerror exit 1

set echo off feedback off verify off termout off lines 1000 pages 0 serveroutput on

SELECT  ev.item
||','|| ev.qty_received
||','|| ev.process_date
||','|| ev.ip_location
||','|| ev.ip_receipt_no
||','|| ev.asn
||','|| ev.order_no
  FROM (SELECT sh.asn_id asn
          FROM tsf_delv sh
         WHERE sh.store_id IN (SELECT location FROM loc_list_detail CROSS JOIN wd_sdp_system_options WHERE loc_list = tds_loc_list)
           AND sh.status IN (0, 1)
     UNION ALL
        SELECT sh.asn_id
          FROM dsd sh
         WHERE sh.store_id IN (SELECT location FROM loc_list_detail CROSS JOIN wd_sdp_system_options WHERE loc_list = tds_loc_list)
           AND sh.status IN (0, 1) ) sv
  JOIN (SELECT LTRIM(RTRIM(REGEXP_REPLACE(et.item, '[^ -~]', ''))) item
              ,LTRIM(RTRIM(REGEXP_REPLACE(et.qty_received, '[^ -~]', ''))) qty_received
              ,LTRIM(RTRIM(REGEXP_REPLACE(et.process_date, '[^ -~]', ''))) process_date
              ,LTRIM(RTRIM(REGEXP_REPLACE(et.ip_location, '[^ -~]', ''))) ip_location
              ,LTRIM(RTRIM(REGEXP_REPLACE(et.ip_receipt_no, '[^ -~]', ''))) ip_receipt_no
              ,LTRIM(RTRIM(REGEXP_REPLACE(et.asn, '[^ -~]', ''))) asn
              ,LTRIM(RTRIM(REGEXP_REPLACE(et.order_no, '[^ -~]', ''))) order_no
          FROM wd_dsi_receipt_all_ext_tab et) ev
    ON (sv.asn = ev.asn)
;

EOF1

echo Copying $EXTTABDIR/${EXTTABFILE2}.temp to $EXTTABDIR/${EXTTABFILE2}    ## copy the temporary 2nd external table file to the 2nd external table file to replace it
cp $EXTTABDIR/${EXTTABFILE2}.temp $EXTTABDIR/${EXTTABFILE2}
err=$?
if [ $err -ne 0 ]; then
   echo =====================================================================
   echo Copy failed - error code = $err
   echo =====================================================================
   exit 1
fi

rm $EXTTABDIR/${EXTTABFILE2}.temp                                           ## remove the temporary 2nd external table file


sqlplus -s ${UP} << EOF2

whenever sqlerror exit 1

set echo off feedback off verify off termout off lines 1000 pages 0 serveroutput on

var err_status NUMBER

DECLARE
   L_program               VARCHAR2(64) := 'Refresh-WD_MV_DSI_RCPT';
   O_error_message         RTK_ERRORS.RTK_TEXT%TYPE;

BEGIN

   :err_status := 0;
   DBMS_MVIEW.REFRESH('WD_MV_DSI_RCPT','c');
   COMMIT;

EXCEPTION
   when OTHERS then
      :err_status := 1;
	  O_error_message := SQL_LIB.CREATE_MSG('FUNCTION_ERROR',
                                            SQLERRM,
                                            L_program,
                                            To_Char(SQLCODE));
      dbms_output.put_line(O_error_message);
END;
/

exit :err_status

EOF2


sqlplus -s ${UP} << EOF3 >$OUTFILEPATH

whenever sqlerror exit 1

set echo off feedback off verify off termout off lines 1000 pages 0 serveroutput on

SELECT ',' || ',' || ',' || ',' || ',' || ',' || '>>>>>>>' || ',' || 'ASN/BOL SUMMARY TO DATE' || ',' || '<<<<<<<' || ',' || ',' || ','
 FROM dual;
SELECT ',' || ',' || ',' || ',' || ',' || ',' || '>>>>>>>' || ',' || 'ASN/BOL SUMMARY TO DATE' || ',' || '<<<<<<<' || ',' || ',' || ','
 FROM dual;
SELECT ',' || ',' || ',' || ',' || ',' || ',' || '>>>>>>>' || ',' || 'ASN/BOL SUMMARY TO DATE' || ',' || '<<<<<<<' || ',' || ',' || ','
 FROM dual;
SELECT ',' || ',' || ',' || ',' || ',' || ',' || '>>>>>>>' || ',' || 'ASN/BOL SUMMARY TO DATE' || ',' || '<<<<<<<' || ',' || ',' || ','
 FROM dual;
SELECT ',' || ',' || ',' || ',' || ',' || ',' || '>>>>>>>' || ',' || 'ASN/BOL SUMMARY TO DATE' || ',' || '<<<<<<<' || ',' || ',' || ','
 FROM dual;

SELECT ',' || ',' || ',' || ',' || 'ASN/BOL NO' || ',' || ',' || ',' || ',' || 'TOTAL IP QTY RECEIVED' || ',' || 'TOTAL QTY EXPECTED' || ',' || ','
  FROM dual;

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

SELECT ',' || ',' || ',' || ',' || ',' || ',' || '>>>>>>>' || ',' || 'CARTON/CONTAINER DETAIL' || ',' || '<<<<<<<' || ',' || ',' || ','
 FROM dual;
SELECT ',' || ',' || ',' || ',' || ',' || ',' || '>>>>>>>' || ',' || 'CARTON/CONTAINER DETAIL' || ',' || '<<<<<<<' || ',' || ',' || ','
 FROM dual;
SELECT ',' || ',' || ',' || ',' || ',' || ',' || '>>>>>>>' || ',' || 'CARTON/CONTAINER DETAIL' || ',' || '<<<<<<<' || ',' || ',' || ','
 FROM dual;
SELECT ',' || ',' || ',' || ',' || ',' || ',' || '>>>>>>>' || ',' || 'CARTON/CONTAINER DETAIL' || ',' || '<<<<<<<' || ',' || ',' || ','
 FROM dual;
SELECT ',' || ',' || ',' || ',' || ',' || ',' || '>>>>>>>' || ',' || 'CARTON/CONTAINER DETAIL' || ',' || '<<<<<<<' || ',' || ',' || ','
 FROM dual;

   SELECT           'IP PROCESS_DATE'
          || ',' || 'ORDER NO'
          || ',' || 'DISTRO NO'
          || ',' || 'DISTRO TYPE'
          || ',' || 'ASN/BOL NO'
          || ',' || 'ASN TYPE'
          || ',' || 'ITEM'
          || ',' || 'CARTON/CONTAINER'
          || ',' || 'IP QTY RECEIVED'
          || ',' || 'QTY EXPECTED'
          || ',' || 'SIM SHIPMENT NO'
          || ',' || 'SHIP DATE'
     FROM dual;

   SELECT           mv.ip_process_date
          || ',' || mv.order_id
          || ',' || '''' || mv.distro_no
          || ',' || mv.distro_type
          || ',' || '''' || mv.asn
          || ',' || mv.asn_type
          || ',' || '''' || mv.item
          || ',' || '''' || mv.carton
          || ',' || mv.item_cart_rcvd_qty
          || ',' || mv.qty_expected
          || ',' || mv.shipment
          || ',' || mv.ship_date
     FROM WD_MV_DSI_RCPT mv
	WHERE mv.asn_type = 'WHD'
 ORDER BY mv.asn, mv.carton, mv.item
;

   SELECT           mv.ip_process_date
          || ',' || mv.order_id
          || ',' || '''' || mv.distro_no
          || ',' || mv.distro_type
          || ',' || '''' || mv.asn
          || ',' || mv.asn_type
          || ',' || '''' || mv.item
          || ',' || '''' || mv.carton
          || ',' || mv.item_cart_rcvd_qty
          || ',' || mv.qty_expected
          || ',' || mv.shipment
          || ',' || mv.ship_date
     FROM WD_MV_DSI_RCPT mv
	WHERE mv.asn_type in ('DSD','DSDASN')
 ORDER BY mv.order_id, mv.asn, mv.item, mv.carton
;

SELECT ',' || ',' || ',' || ',' || ',' || ',' || '>>>>>>>' || ',' || '!!! ADDL RCPT ITEMS FOR COMPLETED SHIPMENTS !!!' || ',' || '<<<<<<<' || ',' || ',' || ','
 FROM dual;
SELECT ',' || ',' || ',' || ',' || ',' || ',' || '>>>>>>>' || ',' || '!!! ADDL RCPT ITEMS FOR COMPLETED SHIPMENTS !!!' || ',' || '<<<<<<<' || ',' || ',' || ','
 FROM dual;
SELECT ',' || ',' || ',' || ',' || ',' || ',' || '>>>>>>>' || ',' || '!!! ADDL RCPT ITEMS FOR COMPLETED SHIPMENTS !!!' || ',' || '<<<<<<<' || ',' || ',' || ','
 FROM dual;
SELECT ',' || ',' || ',' || ',' || ',' || ',' || '>>>>>>>' || ',' || '!!! ADDL RCPT ITEMS FOR COMPLETED SHIPMENTS !!!' || ',' || '<<<<<<<' || ',' || ',' || ','
 FROM dual;
SELECT ',' || ',' || ',' || ',' || ',' || ',' || '>>>>>>>' || ',' || '!!! ADDL RCPT ITEMS FOR COMPLETED SHIPMENTS !!!' || ',' || '<<<<<<<' || ',' || ',' || ','
 FROM dual;

SELECT ',' || ',' || ',' || ',' || 'ASN/BOL NO' || ',' || ',' || 'ITEM' || ',' || ',' || 'IP QTY RECEIVED' || ',' || ',' || ',' || ',' || ','
  FROM dual;

SELECT ',' || ',' || ',' || ',' || '''' || ev.asn || ',' || ',' || '''' || ev.item || ',' || ',' || ev.qty_received || ',' || ',' || ',' || ',' || ','
  FROM (SELECT LTRIM(RTRIM(REGEXP_REPLACE(et.asn, '[^ -~]', ''))) asn
              ,LTRIM(RTRIM(REGEXP_REPLACE(et.item, '[^ -~]', ''))) item
              ,LTRIM(RTRIM(REGEXP_REPLACE(et.qty_received, '[^ -~]', ''))) qty_received
          FROM wd_dsi_receipt_ext_tab et) ev
 WHERE ev.asn NOT IN (SELECT sh.asn_id
                        FROM tsf_delv sh
                       WHERE sh.store_id IN (SELECT location FROM loc_list_detail CROSS JOIN wd_sdp_system_options WHERE loc_list = tds_loc_list)
                         AND sh.status IN (0, 1)
                   UNION ALL
                      SELECT sh.asn_id
                        FROM dsd sh
                       WHERE sh.store_id IN (SELECT location FROM loc_list_detail CROSS JOIN wd_sdp_system_options WHERE loc_list = tds_loc_list)
                         AND sh.status IN (0, 1) )
ORDER BY ev.asn, ev.item
;

EOF3

echo wd_DSI_Receipt.ksh Completed Successfully
exit $err
