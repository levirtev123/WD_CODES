#!/bin/ksh
trap "kill -15 0; exit 15" 1 2 3 15

PROGRAM=`basename $0`

## logfile..
logfile=`date '+%b_%d'`".log"
LOG="$MMHOME/log"

## error file..
ERR=$MMHOME/error/err.${PROGRAM}.`date +'%b_%d'`

echo "START: $PROGRAM: `date`" | tee -a ${LOG}/${logfile}

##################################################################################################################################
###
###  Name        : wd_DSI_Item.ksh
###  Author      : Vittal Setlur
###  Date        : 19 March, 2012
###  Description : This script produces an Item setup extract file for DSI Island Pacific.
###                This script does the following:
###                    EXTRACT : Extracts Item setup data from the eCom tables and writes is to a delimited file.
###                    FTP     : FTPs files out to DSI server.
###
###       Changes: 23-MAR-12: Removed ARCHIVE option.
###                           Removed email option. 
###
###                24-MAR-12: Added another UPDATE statement to update WDPR.wd_ecom_ip_item_attrib.export_to_IP = N after extraction.
###                           Commented out the and "wd_style.export_date IS NULL" from the select...
###                28-MAR-12: Changed country-of-origin to uppercase
###                05-APR-12: Resolved duplicate issue when multiple rec for a given item was found in table: item_supp_country_dim
###                           added condition where dim_object = 'CA' (select dim for case packs only)
###                11-APR-12: Modified script to create extract file in a working folder (/u02/interfaces/external/work) and
###                           and move the final file when there are no errors.
###                12-APR-12: Defaulted weight, height, length and width to 1 when NULL.
###  Brian Kimbel  25-APR-18: Updated for v16
##################################################################################################################################


USAGE="\n USAGE: \n
              For option: EXTRACT: \n
                  $PROGRAM <option> <Delimiter> <output_file> \n\n
              For option: FTP: \n
                  $PROGRAM <option> <UserServer> <FTP-to> \n\n
                       ####################################################################### \n
                       option            = EXTRACT or FTP \n
                       Delimiter         = COMMA or PIPE  (uppercase) \n
                       output_file       = output file name & path (Ex: /opt/apps/datastg/LATEST/interfaces/outbound/dsi/SIMBAITM1) \n
                       UserServer        = User-ID@sFTP_servername (ex: simba_test@wm-flor-ds131)  \n
                       FTP-to            = FTP to Dir path  (no ending forward slash)   \n
                       #######################################################################\n \n "


# Option FTP or EXTRACT
option=${1}

## get dates in the right formats...
DT=`date +"%Y%m%d_%H%M%S`

## Get external work directory path...
(
 sqlplus -s ${UP} <<-ENDSQL
 SET HEADING OFF FEEDBACK OFF VERIFY OFF SHOWMODE OFF
 SET PAGESIZE 0 LINESIZE 550 SQLPROMPT "" ECHO OFF TERMOUT OFF
 select directory_path from dba_directories where directory_name = 'WD_INTERFACE_WORK';
 QUIT;
ENDSQL
) | read WORK

TMPfile="${WORK}/SIMBAITM1_IP_EXT"

case ${option} in
                            FTP)
                                     if [ $# -ne 3 ]
                                     then
                                        echo Number of input parameters: $#
                                        echo -e $USAGE
                                        exit 1
                                     else
                                        FTPserver="${2}"
                                        FTPto="${3}"
                                     fi
                                     ;;
                        EXTRACT)
                                     if [ $# -ne 3 ]
                                     then
                                        echo Number of input parameters: $#
                                        echo -e $USAGE
                                        exit 1
                                     else
                                        case ${2} in
                                             COMMA|PIPE)
                                                               delimit=${2}
                                                               case ${delimit} in
                                                                        COMMA)
                                                                                     DM="','"
                                                                                     DMS=","
                                                                                     ;;
                                                                         PIPE)
                                                                                     DM="'|'"
                                                                                     DMS="|"
                                                                                     ;;
                                                                            *)
                                                                                     echo
                                                                                     echo "Wrong delimiter - try again!!"
                                                                                     echo
                                                                                     echo -e ${USAGE}
                                                                                     exit
                                                                                     ;;
                                                               esac
                                                               ;;
                                                      *)       
                                                               echo
                                                               echo "Wrong Delimit option: ${2}"
                                                               echo -e ${USAGE}
                                                               exit 1
                                                               ;;
                                        esac
                                        op_file="${3}_${DT}.csv"
                                        OUTDIR="${op_file%/*}"
                                        OUTFILE="`basename ${op_file}`"
                                     fi
                                     ;;

                              *)
                                     echo
                                     echo "Bad option used..."
                                     echo -e ${USAGE}
                                     exit 1
                                     ;;

esac




(
  ## Get dates in the right format...
  sqlplus -s ${UP} <<-ENDSQL
  SET HEADING OFF FEEDBACK OFF VERIFY OFF SHOWMODE OFF
  SET PAGESIZE 0 LINESIZE 550 SQLPROMPT "" ECHO OFF TERMOUT OFF
  select to_char(sysdate, 'YYYYMMDDHH24MISS') SDT,
         to_char(get_vdate(), 'YYYYMMDD') VDT,
         to_char(get_vdate(), 'Mon DD, YYYY') TDT
  from dual;
  QUIT;
ENDSQL
) | read SyDT VDT TDT

IP_Extract()
{
  (
    # Select all the transfers from RMS...
    # sqlplus -s ${UP} <<-ENDSQL >${OUTFILE}
    sqlplus -s ${UP} <<-ENDSQL
    SET HEADING OFF FEEDBACK OFF VERIFY OFF SHOWMODE OFF DEFINE OFF
    SET PAGESIZE 0 LINESIZE 550 SQLPROMPT "" ECHO OFF TERMOUT OFF
    col itemdesc format a40 trunc
    select mas.selling_channel||${DM}||                       -- Selling Channel
           mas.ip_dept||${DM}||                               -- Dept
           UPPER(wed.description)||${DM}||                    -- Dept Desc
           mas.ip_class||${DM}||                              -- Class
           UPPER(wec.description)||${DM}||                    -- Class Desc
           mas.ip_vendor||${DM}||                             -- Vendor #
           mas.ip_style||${DM}||                              -- Style #
           mas.vpn||${DM}||                                   -- Vendor_Style
           mas.ip_subclass||${DM}||                           -- Subclass
           UPPER(wes.description)||${DM}||                    -- Subclass Desc
           NULL||${DM}||                                      -- Parent #
           NULL||${DM}||                                      -- Parent
           mas.item||${DM}||                                  -- UPC
           UPPER(mas.short_desc)||${DM}||                     -- UPC Description
           NULL||${DM}||                                      -- Reference #
           mas.ip_color||${DM}||                              -- Color Code
           UPPER(colr.description)||${DM}||                   -- Color Desc
           mas.ip_size||${DM}||                               -- Size Code
           UPPER(siz.description)||${DM}||                    -- Size Desc
           mas.ip_coordinate||${DM}||                         -- Coordinate Code
           UPPER(SUBSTR(c_orig.uda_text, 5, 2))||${DM}||      -- Country of Origin
           mas.ip_character||${DM}||                          -- Character Code
           UPPER(charc.description)||${DM}||                  -- Character Desc
           NVL(issue.issue_no, issue.material_no)||${DM}||    -- SAP Issue Code
           isc.unit_cost||${DM}||                             -- TDS Cost
           il_st.unit_retail||${DM}||                         -- TDS US Retail
           il_st.unit_retail||${DM}||                         -- TDS CA Retail
           il_dlr.unit_retail||${DM}||                        -- DLR Retail
           isc.supp_pack_size||${DM}||                        -- Case Pack Qty
           1||${DM}||                                         -- Distro/Inner Qty
           mas.carton_type||${DM}||                           -- Carton Type
           (case when mas.carton_type = 'C' then 1
                 else NVL(dim.weight, 1)
            end )||${DM}||                                    -- weight
           (case when mas.carton_type = 'C' then 1
                 else NVL(dim.height, 1)
            end )||${DM}||                                    -- Height
           (case when mas.carton_type = 'C' then 1
                 else NVL(dim.length, 1)
            end )||${DM}||                                    -- length
           (case when mas.carton_type = 'C' then 1
                 else NVL(dim.width, 1)
            end )||${DM}||                                    -- Width
           NVL(mas.developed_by, 'P') ||${DM}||                          -- Developed By
           (case when SUBSTR(c_orig.uda_text, 5, 2) = 'US' then 'D'
                 else 'I'
            end)||${DM}||                                     -- Domestic_Import
           (case when gen.uda_value_desc IS NOT NULL then gen.uda_value_desc
                 else 'U'
            end)||${DM}||                                     -- Gender
            mas.promo_code||${DM}||                           -- Promo Code
            mas.ticket_code||${DM}||                          -- Ticket Code
            mas.target_age||${DM}||                           -- Target Age Code
            wd_static.location_specific||${DM}||              -- Location Specific
            NULL||${DM}||                                     -- mas.offer_effective_date||${DM}||                 -- Offer Effective Date
            mas.so_control||${DM}||                           -- Sold Out Control
            weia.drop_ship||${DM}||                           -- Drop Ship
            mas.ship_alone||${DM}||                           -- Item Ship Alone
            NVL2(mas.PZ_CODE, 'Y', 'N')||${DM}||              -- Special Handling
            mas.PZ_CODE||${DM}||                              -- SH Code
            mas.suppress_bo_card||${DM}||                     -- Suppress BO Card
            UPPER(mas.upsell_text)||${DM}||                   -- Upsell Text
            mas.long_sku_class||${DM}||                       -- LS Class
            UPPER(mas.color_ecom_1)||${DM}||                  -- Color Ecom 1
            UPPER(mas.color_ecom_2)||${DM}                    -- Color Ecom 2
       from wdpr.WD_ECOM_IP_ITEM_ATTRIB mas
       join wdpr.WD_ECOM_DEPT wed on ( wed.ip_dept = mas.ip_dept )
       join wdpr.WD_ECOM_CLASS wec on ( wec.ip_dept = mas.ip_dept and wec.ip_class = mas.ip_class )
       join wdpr.WD_ECOM_SUBCLASS wes on ( wes.ip_dept = mas.ip_dept and wes.ip_class = mas.ip_class and wes.ip_subclass = mas.ip_subclass )
       left outer join wdpr.WD_ECOM_IP_COLOR colr on ( colr.ip_color = mas.ip_color )
       left outer join wdpr.WD_ECOM_IP_SIZE siz on ( siz.ip_size = mas.ip_size )
       left outer join uda_item_ff c_orig on ( c_orig.item = mas.item and c_orig.uda_id = 15 )
       left outer join wdpr.WD_ECOM_IP_CHARACTER charc on ( charc.ip_character = mas.ip_character )
       join wdpr.wd_item_attributes issue on ( issue.item = mas.item )
       join item_supp_country isc on ( isc.item = mas.item and isc.primary_supp_ind = 'Y' and primary_country_ind = 'Y' )
       join item_loc il_st on ( il_st.item = mas.item and il_st.loc IN (SELECT location FROM loc_list_detail CROSS JOIN wd_sdp_system_options WHERE loc_list = tds_loc_list) )
       join item_loc il_dlr on ( il_dlr.item = mas.item and il_dlr.loc = 998 )
       left outer join item_supp_country_dim dim on ( dim.item = mas.item and dim.dim_object = 'CA' )
       left outer join ( (select uil.item,
                                 uv.uda_value_desc
                            from uda_item_lov uil, 
                                 uda_values uv
                           where uil.uda_id = uv.uda_id
                             and uil.uda_value = uv.uda_value
                             and uil.uda_id = 2304) gen ) on ( gen.item = mas.item )
       cross join wdpr.WD_ECOM_ITEM_STATIC wd_static
       join wdpr.WD_ECOM_ITEM_ATTRIB weia on ( weia.ip_class = mas.ip_class and weia.ip_vendor = mas.ip_vendor and weia.ip_style = mas.ip_style )
       join wdpr.WD_ECOM_ITEM_STYLE wd_style on ( wd_style.item = mas.item )
      where mas.export_to_ip = 'Y'; 
        -- and wd_style.export_date IS NULL;
       
ENDSQL
  )
} ## End IP_Extract()

Update_Table()
{
  (
    sqlplus -s ${UP} <<-FINI
    SET HEADING OFF FEEDBACK OFF VERIFY OFF SHOWMODE OFF DEFINE OFF
    SET PAGESIZE 0 LINESIZE 550 SQLPROMPT "" ECHO OFF TERMOUT OFF
    clear buffer;
    whenever sqlerror exit 1
    set serveroutput on size 500000
    var prog_status number
    DECLARE
      O_error_message  RTK_ERRORS.RTK_TEXT%TYPE;
      L_program      varchar2(64)  := 'Update WD_ECOM tables';
      L_vdate        DATE          := TO_DATE(${SyDT}, 'YYYYMMDDHH24MISS');
      CURSOR cUpdtEcomItem IS
         select mas.item
           from wdpr.WD_ECOM_IP_ITEM_ATTRIB mas
           join wdpr.WD_ECOM_DEPT wed on ( wed.ip_dept = mas.ip_dept )
           join wdpr.WD_ECOM_CLASS wec on ( wec.ip_dept = mas.ip_dept and wec.ip_class = mas.ip_class )
           join wdpr.WD_ECOM_SUBCLASS wes on ( wes.ip_dept = mas.ip_dept and wes.ip_class = mas.ip_class and wes.ip_subclass = mas.ip_subclass )
           left outer join wdpr.WD_ECOM_IP_COLOR colr on ( colr.ip_color = mas.ip_color )
           left outer join wdpr.WD_ECOM_IP_SIZE siz on ( siz.ip_size = mas.ip_size )
           left outer join uda_item_ff c_orig on ( c_orig.item = mas.item and c_orig.uda_id = 15 )
           left outer join wdpr.WD_ECOM_IP_CHARACTER charc on ( charc.ip_character = mas.ip_character )
           join wdpr.wd_item_attributes issue on ( issue.item = mas.item )
           join item_supp_country isc on ( isc.item = mas.item and isc.primary_supp_ind = 'Y' and primary_country_ind = 'Y' )
           join item_loc il_st on ( il_st.item = mas.item and il_st.loc IN (SELECT location FROM loc_list_detail CROSS JOIN wd_sdp_system_options WHERE loc_list = tds_loc_list) )
           join item_loc il_dlr on ( il_dlr.item = mas.item and il_dlr.loc = 998 )
           left outer join item_supp_country_dim dim on ( dim.item = mas.item and dim.dim_object = 'CA' )
           left outer join ( (select uil.item,
                                     uv.uda_value_desc
                                from uda_item_lov uil,
                                     uda_values uv
                               where uil.uda_id = uv.uda_id
                                 and uil.uda_value = uv.uda_value
                                 and uil.uda_id = 2304) gen ) on ( gen.item = mas.item )
           cross join wdpr.WD_ECOM_ITEM_STATIC wd_static
           join wdpr.WD_ECOM_ITEM_ATTRIB weia on ( weia.ip_class = mas.ip_class and weia.ip_vendor = mas.ip_vendor and weia.ip_style = mas.ip_style )
           join wdpr.WD_ECOM_ITEM_STYLE wd_style on ( wd_style.item = mas.item )
          where mas.export_to_ip = 'Y';
            -- and wd_style.export_date IS NULL;

      TYPE cUpdtEcomItem_tbl IS TABLE OF cUpdtEcomItem%ROWTYPE;
      cUpdtEcomItem_t cUpdtEcomItem_tbl;

    BEGIN

      cUpdtEcomItem_t := cUpdtEcomItem_tbl();

      OPEN cUpdtEcomItem;
      LOOP
         FETCH cUpdtEcomItem BULK COLLECT INTO cUpdtEcomItem_t LIMIT 500;
         FOR i in 1 .. cUpdtEcomItem_t.COUNT LOOP
             -- dbms_output.put_line('DEBUG: inside loop - '||i||'  '||cUpdtEcomItem_t(i).item);
             
             -- Update wdpr.wd_ecom_ip_item_attrib
             UPDATE wdpr.wd_ecom_ip_item_attrib w
                SET export_to_IP = 'N'
              WHERE item = cUpdtEcomItem_t(i).item;

             -- Update wdpr.wd_ecom_item_style
             UPDATE wdpr.wd_ecom_item_style ws
                SET export_date = L_vdate
              WHERE item = cUpdtEcomItem_t(i).item;

         END LOOP;

         EXIT WHEN cUpdtEcomItem%NOTFOUND;

      END LOOP;
      CLOSE cUpdtEcomItem;
 
       COMMIT;
      :prog_status := 0;

    EXCEPTION
      WHEN others THEN
         O_error_message := SQL_LIB.CREATE_MSG('PACKAGE_ERROR',
                                                  SQLERRM,
                                                  L_program,
                                                  to_char(SQLCODE));
         :prog_status := 1;
         dbms_output.put_line('DEBUG: Error in block...'|| O_error_message);
         ROLLBACK;
    END;
    /

    EXIT :prog_status;

FINI
  )

} ## Update_Table()

case ${option} in
        EXTRACT)
                   echo "Creating Item setup extract for DSI IP....."
                   IP_Extract > ${TMPfile} 2>&1

                   if [ $? -ne 0 ]
                   then
                      echo "Error while extracting, check ${op_file} file.."
                      exit 1
                   fi

                   if [ ! -s "${TMPfile}" ]
                   then
                      echo "No extract file created..."
                      rm -f ${TMPfile} 2>&1
                      exit
                   fi

                   Update_Table 2>&1
                   if [ $? -ne 0 ]
                   then
                      echo "Error while updating table - check AppWorx logs.."
                      echo
                      exit 1
                   fi

                   mv ${TMPfile} ${op_file} >/dev/null 2>&1
                   if [ $? -ne 0 ]
                   then
                      echo "Error while moving ${TMPfile} to ${op_file}"
                      exit 1
                   fi
                   ;;

            FTP)
                   echo "FTPing file to DSI-IP...."

                   sftp "${FTPserver}" <<-EOFTP 2>&1
                   mput ${FTPto}
                   bye
EOFTP
                   ;;


            *)
                   echo
                   echo "Wrong option..!!"
                   echo
                   echo -e ${USAGE}
                   exit
                   ;;

esac

echo "END: $PROGRAM: Successful `date`" | tee -a ${LOG}/${logfile}
