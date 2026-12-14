#!/bin/ksh
trap "kill -15 0; exit 15" 1 2 3 15

echo "START: `date`"

##################################################################################################################################
## Changes....
##
#  02-DEC-11: Removed using order no in the file name (for DSD extracts) - changed to use shipment-no instead
#  05-DEC-11: Added a prefix to the shipment number (T or P), which is used in the file-name
#  11-JAN-12: Added WDW/DLR at the end of file-name for TSF/ALC/TSFALC files..
#  11-JAN-12: Added PO# at the end of file-name for DSD extracts.
#  25-JAN-12: Add PO# to the end of DSD-extract file.
#  25-FEB-13: RM12456801 - Add Anticipate Date (Brian Stewart)
#  25-APR-18: Updated for v16 (Brian Kimbel)
#  02-NOV-18: Rewritten and enhanced for Linux  replaced uuencode with -a for file attachments 
#             added parameters {From_Mailbox} ${Subject}  Body_Text_File_Path(ALEXC058)
#              
#
#  
##################################################################################################################################


PROGRAM=`basename $0`
USAGE="\n USAGE: \n
              For option: PO: \n
                  $PROGRAM <option> <Days> <ASN> <POfile> <Delimiter> <output_file> <arch-dir> <email-switch> <email file> <Body_Text_File_Path> <from_mail_box>  <subject>  \n\n
              For option: TSF or ALC or TSFALC: \n
                  $PROGRAM <option> <wh> <Days> <ASN> <Delimiter> <output_file> <arch-dir> <email-switch> <email file> \n\n
                       ####################################################################### \n
                       option            = TSF or ALC or PO or TSFALC (for both alc/tsf) \n
                       wh                = WDW or DLR (Not required if option = PO) \n
                       Days              = No of days before VDATE extract required; 0 if extract of today's shipments required \n
                       ASN               = ASN_Y (want ASN) or ASN_N (don't want ASN) \n
                       POfile            = PO_C (for combined PO file) or PO_B (for file broken by PO) - Not required if option = TSF/ALC/TSFALC \n
                       Delimiter         = COMMA or PIPE  (uppercase) \n
                       output_file       = output file name & path \n
                       arch_dir          = archive dir path (without ending slash) \n
                       email             = EMAIL_Y (for yes) EMAIL_N (for no) \n
                       email_file        = email filename with full path (Not required if email = EMAIL_N) \n 
					   Body_Path         =subject blank body
                       from_mail_box     = Environment specific  {LATEST || STAGE|| PROD}
					   subject           = Environment specific Prefix {LATEST || STAGE|| PROD}
                       #######################################################################\n \n "

option=${1}

# Test for the number of input arguments
if [ ${option} = "PO" ] 2> /dev/null
then
   if [ $# -lt 8 ]
   then
      echo
      echo Number of input parameters: $#
      echo
      echo -e $USAGE
      exit 1
   else
      days=${2}
      asn=${3}

      case ${4} in
        PO_B|PO_C)
                   pofile=${4}
                   ;;
                *)
                   echo
                   echo "wrong PO file type - try again!!!"
                   echo
                   echo -e ${USAGE}
                   exit
                   ;;
      esac
      

   fi
else
   if [ $# -lt 8 ]
   then
      echo Number of input parameters: $#
      echo -e $USAGE
      exit 1
   else
      wh=${2}
      days=${3}
      asn=${4}
      
      case ${wh} in
        WDW)
                   AND="and s.from_loc in (200, 201)"
                   NOT_AFTER_DAYS="1"
                   ;;
        DLR)
                   AND="and s.from_loc in (100, 998)"
                   NOT_AFTER_DAYS="4"
                   ;;
          *)
                   echo
                   echo "wrong warehouse - try again!!!"
                   echo
                   echo -e ${USAGE}
                   exit
                   ;;
      esac

   fi
fi

case ${5} in
    COMMA|PIPE)
                  delimit=${5}
                  ;;
             *)   
                  echo
                  echo "Wrong Delimit option"
                  echo -e ${USAGE}
                  exit
                  ;;
esac

op_file=${6}

if [ ! -d "${7}" ]
then
   echo
   echo "Please enter correct archive dir path.."
   echo
   echo -e ${USAGE}
   exit
else
   arch_dir=${7}
fi

email=${8}
email_file=${9}
Body_Text_File_Path=${10}
From_Mailbox=${11}
Subject=${12}
echo "From_Mailbox=${From_Mailbox}"
echo "Subject=${Subject}"
let i=0
let hdr=0

# DT=`date +"%m%d%Y`
# TDT=`date +"%b %d, %Y`
OUTDIR="${op_file%/*}"
OUTFILE="`basename ${op_file}`"
ARCHPODIR="${arch_dir}"

(
  ## Get dates in the right format...
  sqlplus -s ${UP} <<-ENDSQL
  SET HEADING OFF FEEDBACK OFF VERIFY OFF SHOWMODE OFF
  SET PAGESIZE 0 LINESIZE 550 SQLPROMPT "" ECHO OFF TERMOUT OFF
  select to_char(get_vdate() - ${days}, 'YYYYMMDD') DT,
         to_char(get_vdate() - ${days}, 'Mon DD, YYYY') TDT
  from dual;
  QUIT;
ENDSQL
) | read DT TDT

TSFALC()
{
  (
    # Select all the transfers and allocation shipments from RMS...
    # sqlplus -s ${UP} <<-ENDSQL >${OUTFILE}
    sqlplus -s ${UP} <<-ENDSQL
    SET HEADING OFF FEEDBACK OFF VERIFY OFF SHOWMODE OFF DEFINE OFF
    SET PAGESIZE 0 LINESIZE 550 SQLPROMPT "" ECHO OFF TERMOUT OFF
    col itemdesc format a40 trunc
    select ship.shipment||':::'||
           ship.item||${DM}||
           ${RULE}
           ship.ship_date||${DM}||
           ship.to_loc||${DM}||
           ${ASN_YN}
     from (
            select 'T'||s.shipment shipment,
                   ss.item,
                   TO_CHAR(s.ship_date, 'MM/DD/YYYY') ship_date,
                   REPLACE(s.to_loc, (select to_number(code_desc) from wd_code_detail where CODE_TYPE = 'SDPL' and CODE = 'SHPDIS'), 11111211) to_loc,
                   SUM(ss.qty_expected) qty_expected,
                   ROUND(ss.unit_cost, 2) unit_cost,
                   s.bol_no asn,
                   TO_CHAR(NVL(t.not_after_date, s.ship_date + (1 + ${NOT_AFTER_DAYS})), 'MM/DD/YYYY') anticipate_date
              from shipment s,
                   shipsku ss,
                   (SELECT tsf_no, DECODE((not_after_date - ${NOT_AFTER_DAYS} - SYSDATE) - ABS(not_after_date - ${NOT_AFTER_DAYS} - SYSDATE), 0, not_after_date, NULL) not_after_date
                      FROM tsfhead
                     WHERE to_loc IN (SELECT location FROM loc_list_detail CROSS JOIN wd_sdp_system_options WHERE loc_list = tds_loc_list)
                       AND status <> 'C') t
             where s.shipment = ss.shipment
               and s.status_code <> 'R'
               and ss.distro_no = t.tsf_no
               ${AND}
               and s.ship_date = get_vdate() - ${days}
              group by s.shipment,
                       ss.item, 
                       ship_date,
                       s.to_loc,
                       unit_cost,
                       s.bol_no,
                       TO_CHAR(NVL(t.not_after_date, s.ship_date + (1 + ${NOT_AFTER_DAYS})), 'MM/DD/YYYY')
        UNION ALL
            select 'T'||s.shipment shipment,
                   ss.item,
                   TO_CHAR(s.ship_date, 'MM/DD/YYYY') ship_date,
                   REPLACE(s.to_loc, (select to_number(code_desc) from wd_code_detail where CODE_TYPE = 'SDPL' and CODE = 'SHPDIS'), 11111211) to_loc,
                   SUM(ss.qty_expected) qty_expected,
                   ROUND(ss.unit_cost, 2) unit_cost,
                   s.bol_no asn,
                   TO_CHAR(NVL(a.not_after_date, s.ship_date + (1 + ${NOT_AFTER_DAYS})), 'MM/DD/YYYY') anticipate_date
              from shipment s,
                   shipsku ss,
                   (SELECT alloc_no, NULL not_after_date
                      FROM alloc_header
                     WHERE alloc_no IN (SELECT alloc_no
                                          FROM alloc_detail
                                         WHERE to_loc IN (SELECT location FROM loc_list_detail CROSS JOIN wd_sdp_system_options WHERE loc_list = tds_loc_list))
                       AND status <> 'C') a
             where s.shipment = ss.shipment
               and s.status_code <> 'R'
               and ss.distro_no = a.alloc_no
               ${AND}
               and s.ship_date = get_vdate() - ${days}
            group by s.shipment,
                     ss.item,
                     ship_date,
                     s.to_loc,
                     unit_cost,
                     s.bol_no,
                     TO_CHAR(NVL(a.not_after_date, s.ship_date + (1 + ${NOT_AFTER_DAYS})), 'MM/DD/YYYY')
        ) ship
    group by ship.shipment,
             ship.item,
             ship.ship_date,
             ${GRP_BY}
    order by ship.shipment,
             ship.ship_date,
             ship.item
    /
    exit;
ENDSQL
  )
}

TSF()
{
  (
    # Select all the transfers from RMS...
    # sqlplus -s ${UP} <<-ENDSQL >${OUTFILE}
    sqlplus -s ${UP} <<-ENDSQL
    SET HEADING OFF FEEDBACK OFF VERIFY OFF SHOWMODE OFF DEFINE OFF
    SET PAGESIZE 0 LINESIZE 550 SQLPROMPT "" ECHO OFF TERMOUT OFF
    col itemdesc format a40 trunc
    select ship.shipment||':::'||
           ship.item||${DM}||
           ${RULE}
           ship.ship_date||${DM}||
           ship.to_loc||${DM}||
           ${ASN_YN}
      from (select 'T'||s.shipment shipment,
                   ss.item,
                   TO_CHAR(ship_date, 'MM/DD/YYYY') ship_date,
                   REPLACE(to_loc, (select to_number(code_desc) from wd_code_detail where CODE_TYPE = 'SDPL' and CODE = 'SHPDIS'), 11111211) to_loc,
                   SUM(ss.qty_expected) qty_expected,
                   ROUND(ss.unit_cost, 2) unit_cost,
                   bol_no asn,
                   TO_CHAR(NVL(t.not_after_date, s.ship_date + (1 + ${NOT_AFTER_DAYS})), 'MM/DD/YYYY') anticipate_date
              from shipment s,
                   shipsku ss,
                   (SELECT tsf_no, DECODE((not_after_date - ${NOT_AFTER_DAYS} - SYSDATE) - ABS(not_after_date - ${NOT_AFTER_DAYS} - SYSDATE), 0, not_after_date, NULL) not_after_date
                      FROM tsfhead
                     WHERE to_loc IN (SELECT location FROM loc_list_detail CROSS JOIN wd_sdp_system_options WHERE loc_list = tds_loc_list)
                       AND status <> 'C') t
             where s.shipment = ss.shipment
               and s.status_code <> 'R'
               and ss.distro_no = t.tsf_no
               ${AND}
               and s.ship_date = get_vdate() - ${days}
             group by s.shipment,
                       ss.item,
                       s.ship_date,
                       s.to_loc, 
                       unit_cost,
                       s.bol_no,
                       TO_CHAR(NVL(t.not_after_date, s.ship_date + (1 + ${NOT_AFTER_DAYS})), 'MM/DD/YYYY')
           ) ship
     order by ship.shipment,
              ship.item
     /
    exit;
ENDSQL
  )
} ## End TSF()

ALC()
{
  (
    # Select all the Allocations from RMS...
    # sqlplus -s ${UP} <<-ENDSQL >${OUTFILE}
    sqlplus -s ${UP} <<-ENDSQL
    SET HEADING OFF FEEDBACK OFF VERIFY OFF SHOWMODE OFF DEFINE OFF
    SET PAGESIZE 0 LINESIZE 550 SQLPROMPT "" ECHO OFF TERMOUT OFF
    col itemdesc format a40 trunc
    select ship.shipment||':::'||
           ship.item||${DM}||
           ${RULE}
           ship.ship_date||${DM}||
           ship.to_loc||${DM}||
           ${ASN_YN}
      from (select 'A'||s.shipment shipment,
                   ss.item,
                   TO_CHAR(s.ship_date, 'MM/DD/YYYY') ship_date,
                   REPLACE(s.to_loc, (select to_number(code_desc) from wd_code_detail where CODE_TYPE = 'SDPL' and CODE = 'SHPDIS'), 11111211) to_loc,
                   SUM(ss.qty_expected) qty_expected,
                   ROUND(ss.unit_cost, 2) unit_cost,
                   bol_no asn,
                   TO_CHAR(NVL(a.not_after_date, s.ship_date + (1 + ${NOT_AFTER_DAYS})), 'MM/DD/YYYY') anticipate_date
              from shipment s,
                   shipsku ss,
                   (SELECT alloc_no, NULL not_after_date
                      FROM alloc_header
                     WHERE alloc_no IN (SELECT alloc_no
                                          FROM alloc_detail
                                         WHERE to_loc IN (SELECT location FROM loc_list_detail CROSS JOIN wd_sdp_system_options WHERE loc_list = tds_loc_list) )
                       AND status <> 'C') a
             where s.shipment = ss.shipment
               and s.status_code <> 'R'
               and ss.distro_no = a.alloc_no
               ${AND}
               and s.ship_date = get_vdate() - ${days}
             group by s.shipment,
                      ss.item,
                      s.ship_date,
                      s.to_loc,
                      unit_cost,
                      s.bol_no,
                      TO_CHAR(NVL(a.not_after_date, s.ship_date + (1 + ${NOT_AFTER_DAYS})), 'MM/DD/YYYY')
           ) ship
     order by ship.shipment,
              ship.item
    /
    exit;
ENDSQL
  )
}

PO()
{
  (
    # Select all the POs from RMS...
    # sqlplus -s ${UP} <<-ENDSQL >${OUTFILE}
    sqlplus -s ${UP} <<-ENDSQL
    SET HEADING OFF FEEDBACK OFF VERIFY OFF SHOWMODE OFF DEFINE OFF
    SET PAGESIZE 0 LINESIZE 550 SQLPROMPT "" ECHO OFF TERMOUT OFF
    col itemdesc format a40 trunc
    select ship.shipment||':::'||
           ship.order_no||':::'||
           ship.item||${DM}||
           ${RULE}
           ship.ship_date||${DM}||
           ship.to_loc||${DM}||
           ${ASN_YN}||${DM}||
           ship.anticipate_date
      from (select 'P'||s.shipment shipment,
                   LPAD(s.order_no,8,0) order_no,
                   ss.item,
                   TO_CHAR(s.ship_date, 'MM/DD/YYYY') ship_date,
                   REPLACE(s.to_loc, (select to_number(code_desc) from wd_code_detail where CODE_TYPE = 'SDPL' and CODE = 'SHPDIS'), 11111211) to_loc,
                   SUM(ss.qty_expected) qty_expected,
                   ROUND(ss.unit_cost, 2) unit_cost,
                   s.asn asn,
                   TO_CHAR(NVL(oh.not_after_date, s.ship_date + 7), 'MM/DD/YYYY') anticipate_date
              from shipment s,
                   shipsku ss,
                   (SELECT order_no, not_after_date
                      FROM ordhead
                     WHERE location IN (SELECT location FROM loc_list_detail CROSS JOIN wd_sdp_system_options WHERE loc_list = tds_loc_list)
                       AND status = 'A') oh
             where s.shipment = ss.shipment
               and s.order_no = oh.order_no
               and s.status_code <> 'R'
               and s.ship_date = get_vdate() - ${days}
             group by s.shipment,
                      s.order_no,
                      ss.item,
                      s.ship_date,
                      s.to_loc,
                      unit_cost,
                      s.asn,
                      TO_CHAR(NVL(oh.not_after_date, s.ship_date + 7), 'MM/DD/YYYY')
           ) ship
    order by ship.shipment,
             ship.item
    /
    exit;
ENDSQL
  ) | while read POrec
  do
  {
     CurrShip=`echo ${POrec} | awk -F":::" '{print $1}'`
     CurrPO=`echo ${POrec} | awk -F":::" '{print $2}'`
     POdata=`echo ${POrec} | awk -F":::" '{print $3}'`
	
	if [ ${pofile} = "PO_B" ] 2> /dev/null
     then
        if [ "${CurrShip}" != "${PrevShip}" ]
        then
           PrevShip="${CurrShip}"
           OUTFILE="${OUTDIR}/${POFILE}_${CurrShip}_${CurrPO}.csv"
           if [ "${email}" = "EMAIL_N" ]
           then
              echo ${Heading} > ${OUTFILE}
           fi
        fi
     else
        OUTFILE="${OUTDIR}/${POFILE}.csv"

        if [ ${hdr} -eq 0 ]
        then
           if [ "${email}" = "EMAIL_N" ]
           then
              echo ${Heading} > ${OUTFILE}
           fi
           let hdr=1
        fi  
     fi

     ## write PO data to file....
     echo ${POdata} >> ${OUTFILE}
  }
  done
}


case ${delimit} in
         COMMA)
                   DM="','"
                   DMS=","
                   RULE="(select TRANSLATE(REPLACE(REPLACE(substr(desc_up,0,40), CHR(9)), ',', ' '), '&\"''', '/i') from item_master where item = ship.item)||${DM}||"
                   ;;
          PIPE)   
                   DM="'|'"
                   DMS="|"
                   RULE="(select TRANSLATE(REPLACE(substr(desc_up,0,40), CHR(9)), '&\"''', '/i') from item_master where item = ship.item)||${DM}||"
                   ;;
             *)   
                   echo
                   echo "Wrong delimiter - try again!!"
                   echo
                   echo -e ${USAGE}
                   exit
                   ;;
esac

case ${asn} in
       ASN_Y)
                   if [ ${option} = "TSFALC" ] 2> /dev/null
                   then
                      ASN_YN="SUM(ship.qty_expected)||${DM}||ship.unit_cost||${DM}||ship.asn"
                      GRP_BY="ship.to_loc, ship.unit_cost, ship.asn"
                      Heading="Trans Level #${DMS}Trans Level${DMS}Pickup Date${DMS}Rec Store #${DMS}Allocation${DMS}Cost${DMS}SIMBA ASN"
                   elif [ ${option} = "PO" ] 2> /dev/null
                   then
                      ASN_YN="ship.qty_expected||${DM}||ship.unit_cost||${DM}||ship.asn||${DM}||ship.order_no"
                      Heading="Trans Level #${DMS}Trans Level${DMS}Pickup Date${DMS}Rec Store #${DMS}Allocation${DMS}Cost${DMS}SIMBA ASN${DMS}PO NUMBER${DMS}Anticipate Date"
                   else
                      ASN_YN="ship.qty_expected||${DM}||ship.unit_cost||${DM}||ship.asn"
                      Heading="Trans Level #${DMS}Trans Level${DMS}Pickup Date${DMS}Rec Store #${DMS}Allocation${DMS}Cost${DMS}SIMBA ASN"
                   fi
                   ;;
       ASN_N)
                   if [ ${option} = "TSFALC" ] 2> /dev/null
                   then
                      ASN_YN="SUM(ship.qty_expected)||${DM}||ship.unit_cost"
                      GRP_BY="ship.to_loc, ship.unit_cost"
                      Heading="Trans Level #${DMS}Trans Level${DMS}Pickup Date${DMS}Rec Store #${DMS}Allocation${DMS}Cost"
                   elif [ ${option} = "PO" ] 2> /dev/null
                   then
                      ASN_YN="ship.qty_expected||${DM}||ship.unit_cost||${DM}||ship.order_no"
                      Heading="Trans Level #${DMS}Trans Level${DMS}Pickup Date${DMS}Rec Store #${DMS}Allocation${DMS}Cost${DMS}PO NUMBER${DMS}Anticipate Date"
                   else
                      ASN_YN="ship.qty_expected"
                      Heading="Trans Level #${DMS}Trans Level${DMS}Pickup Date${DMS}Rec Store #${DMS}Allocation${DMS}Cost"
                   fi
                   ;;
           *)  
                   echo
                   echo "Wrong ASN switch!!"
                   echo
                   echo -e ${USAGE}
                   exit
                   ;;
esac
                   
case ${email} in
        EMAIL_Y)
                   if [ ! -e "${email_file}" ] 2>&1
                   then
                      echo
                      echo "Email file: ${email_file} does not exist..!!"
                      echo
                      echo -e ${USAGE}
                      exit
                   else
                      ## read email file....
                      MailTo=`cat "${email_file}"`
                   fi
                   ;;
        EMAIL_N) 
                   ## just write to output dir...
                   ;;
              *)
                   echo
                   echo "Wrong email option!!"
                   echo
                   echo $-e {USAGE}
                   exit
                   ;;

esac

case ${option} in
          TSF)
                   echo "Creating Transfer extract for XPO store: "
                   SFILE="${OUTFILE%.*}_${DT}"

                   echo "Checking extract for ${wh}....."
                   TSF | while read ShipRec 2>&1
                   do
                   {
                      CurrShip=`echo ${ShipRec} | awk -F":::" '{print $1}'`
                      ShipData=`echo ${ShipRec} | awk -F":::" '{print $2}'`
                      
                      if [ "${CurrShip}" != "${PrevShip}" ]
                      then
                         PrevShip="${CurrShip}"
                         OUTFILE="${OUTDIR}/${SFILE}_${CurrShip}_${wh}.csv"
                         if [ "${email}" = "EMAIL_N" ]
                         then
                            echo ${Heading} > ${OUTFILE}
                         fi
                      fi
                      echo ${ShipData} >> ${OUTFILE}
                   }
                   done

                   if [ ! -s ${OUTDIR}/${SFILE}*.csv ]
                   then
                      echo "No ${wh} Transfer Shipment data for ${TDT}"
                      exit
                   else
                      echo "${wh} Shipment data extracted for ${TDT}"
                   fi
                      
                   if [ ${email} = "EMAIL_Y" ] 2>&1
                   then
                   
                     	echo "Sending Email(s) with File Attachment(s)..."					 
Email_Cmd="mailx -S from='${From_Mailbox}' -s '${Subject} ${wh} Transfer Shipment to XPO store Extract for- ${TDT} '"
                        for File_Attachment in `ls -1 ${OUTDIR}/${SFILE}*.csv`
                         do
                         Email_Cmd="${Email_Cmd} -a '${File_Attachment}'"
                          done
                         Email_Cmd="${Email_Cmd} ${MailTo}"
                          echo "Email_Cmd=${Email_Cmd}"
                          eval ${Email_Cmd} <${Body_Text_File_Path}
                   
                      if [ $? == 0 ]
                      then
                         echo "Moving emailed files into archive dir..."
                         find ${OUTDIR} -name ${SFILE}*.csv | while read f; do mv ${f} ${ARCHPODIR}/`basename ${f}`".DONE"; done;
                      fi
                   fi
                   ;;

          ALC)
                   echo "Creating alloc extract for XPO store"
                   SFILE="${OUTFILE%.*}_${DT}"
                   
                   echo "Checking Alloc Shipment extract for ${wh}....."
                   ALC | while read ShipRec  2>&1
                   do
                   {
                      CurrShip=`echo ${ShipRec} | awk -F":::" '{print $1}'`
                      ShipData=`echo ${ShipRec} | awk -F":::" '{print $2}'`

                      if [ "${CurrShip}" != "${PrevShip}" ]
                      then
                         PrevShip="${CurrShip}"
                         OUTFILE="${OUTDIR}/${SFILE}_${CurrShip}_${wh}.csv"
                         if [ "${email}" = "EMAIL_N" ]
                         then
                            echo ${Heading} > ${OUTFILE}
                         fi
                      fi
                      echo ${ShipData} >> ${OUTFILE}
                   }
                   done

                   if [ ! -s ${OUTDIR}/${SFILE}*.csv ]
                   then
                      echo "No ${wh} Alloc Shipment data for ${TDT}"
                      exit
                   else
                      echo "${wh} Alloc Shipment data extracted for ${TDT}"
                   fi
   
                   if [ ${email} = "EMAIL_Y" ] 2>&1
                   then
                      echo "emailing file...${OUTFILE} "

					   	echo "Sending Email(s) with File Attachment(s)..."					 
	                    Email_Cmd="mailx -S from='${From_Mailbox}' -s '${Subject} ${wh} to XPO store Alloc Shipment Extract for - ${TDT} '"
                        for File_Attachment in `ls -1 ${OUTDIR}/${SFILE}*.csv`
                         do
                         Email_Cmd="${Email_Cmd} -a '${File_Attachment}'"
                          done
                         Email_Cmd="${Email_Cmd} ${MailTo}"
                          echo "Email_Cmd=${Email_Cmd}"
                          eval ${Email_Cmd} <${Body_Text_File_Path}

                      if [ $? == 0 ]
                      then
                         echo "Moving emailed file/s into archive dir..."
                         find ${OUTDIR} -name ${SFILE}*.csv | while read f; do mv ${f} ${ARCHPODIR}/`basename ${f}`".DONE"; done;
                      fi
                   fi
                   ;;
       TSFALC)
                   echo "Creating combined transfer-alloc extract for XPO store"
                   SFILE="${OUTFILE%.*}_${DT}"

                   echo "Checking combined alloc-transfer extract for ${wh}....."
                   TSFALC | while read ShipRec  2>&1
                   do
                   {
                      CurrShip=`echo ${ShipRec} | awk -F":::" '{print $1}'`
                      ShipData=`echo ${ShipRec} | awk -F":::" '{print $2}'`

                      if [ "${CurrShip}" != "${PrevShip}" ]
                      then
                         PrevShip="${CurrShip}"
                         OUTFILE="${OUTDIR}/${SFILE}_${CurrShip}_${wh}.csv"
                         if [ "${email}" = "EMAIL_N" ]
                         then
                            echo ${Heading} > ${OUTFILE}
                         fi
                      fi
                      echo ${ShipData} >> ${OUTFILE}
                   }
                   done

                   if [ ! -s ${OUTDIR}/${SFILE}*.csv ]
                   then
                      echo "No ${wh} Alloc-Transfer Shipment data for ${TDT}"
                      exit
                   else
                      echo "${wh} Alloc-Transfer Shipment data extracted for ${TDT}"
                   fi
                   
                   if [ ${email} = "EMAIL_Y" ] 2>&1
                   then
                     echo "Sending Email(s) with File Attachment(s)..."					 
	                    Email_Cmd="mailx -S from='${From_Mailbox}' -s '${Subject} ${wh} to XPO store Alloc-Transfer Shipment Extract for - ${TDT} '"
                        for File_Attachment in `ls -1 ${OUTDIR}/${SFILE}*.csv`
                         do
                         Email_Cmd="${Email_Cmd} -a '${File_Attachment}'"
                          done
                         Email_Cmd="${Email_Cmd} ${MailTo}"
                          echo "Email_Cmd=${Email_Cmd}"
                          eval ${Email_Cmd} <${Body_Text_File_Path}
 
                      if [ $? == 0 ]
                      then
                         echo "Moving emailed file/s into archive dir..."
                         find ${OUTDIR} -name ${SFILE}*.csv | while read f; do mv ${f} ${ARCHPODIR}/`basename ${f}`".DONE"; done;
                      fi
                   fi
                   ;;

           PO)
                   echo "Creating PO extract for XPO store"
                   POFILE="${OUTFILE%.*}_${DT}"

                   ## Call PO function...
                   PO

                   if [ ! -s ${OUTDIR}/${POFILE}*.csv ]
                   then
                      echo "No PO Shipment data for ${TDT}"
                   else
                      echo "PO Shipment data extracted for ${TDT}"

                      if [ ${email} = "EMAIL_Y" ] 2>&1
                      then

					  echo -e "Sending Email(s) with File Attachment(s)..."	
 Email_Cmd="mailx -S from='${From_Mailbox}' -s '${Subject} DSD Shipment to XPO store Extract for- ${TDT}'"
                        for File_Attachment in `ls -1 ${OUTDIR}/${POFILE}*.csv`
                         do
                         Email_Cmd="${Email_Cmd} -a '${File_Attachment}'"
                          done
                         Email_Cmd="${Email_Cmd} ${MailTo}"
                          echo  "Email_Cmd=${Email_Cmd}"
                          eval ${Email_Cmd} <${Body_Text_File_Path}

                         if [ $? == 0 ]
                         then
                             echo -e "Moving emailed file/s into archive dir..."
                             find ${OUTDIR} -name ${POFILE}*.csv | while read f; do mv ${f} ${ARCHPODIR}/`basename ${f}`".DONE"; done;
                         fi
                      fi
                   fi
                   ;;


            *)
                   echo
                   echo "Wrong option..!!"
                   echo
                   echo -e ${USAGE}
                   exit
                   ;;

esac

echo "END: `date`"
