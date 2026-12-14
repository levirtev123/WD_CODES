#!/bin/ksh
trap "kill -15 0; exit 15" 1 2 3 15

## logfile..
logfile=`date '+%b_%d'`".log"
LOG="$MMHOME/log"

PROGRAM=`basename $0`
echo "START: $PROGRAM: `date`" >> ${LOG}/${logfile}

##################################################################################################################################
###
###  Name        : wd_DSI_Item_Pristine.ksh
###  Author      : Vittal Setlur
###  Date        : 22 March, 2012
###  Description : This script parses out DSI report file and produces a clean-file for DSI and an error-file .
###
###  Changes     : Date: 27-MAR-12: stripped out bad data before writing to cleean-file (for DSI)
###                      29-MAR-12: Moved old program back since the change to this misunderstood. 
###                                 Users still want an entire style family rejected if even one item in it has an error.
###                      11-APR-12: Check for empty files and flag appropriatly.
###
###  Brian Kimbel  25-APR-18: Updated for v16
##################################################################################################################################

USAGE="\n USAGE: \n
                  $PROGRAM <Infile> <SingleOrCat> <Clean_file> <Error_file> \n\n
                       ####################################################################### \n
                       InFile            = Error Report File with full path (ex: /opt/apps/datastg/LATEST/interfaces/inbound/dsi/SIMBAITM1 ) \n
                       SingCat           = S (Single) or C (Concatenated) - processed as single or concat, in case multiple input files are found \n
                       Clean_file        = Clean File prefix with full path (ex: /opt/apps/datastg/LATEST/interfaces/outbound/dsi/SIMBAITM2 ) \n
                       Error_file        = Error File prefix with full path (ex: /opt/apps/datastg/LATEST/interfaces/external/SIMBA_ITEM_ERROR ) \n
                       #######################################################################\n \n "
if [ $# -ne 4 ]
then
   echo Number of input parameters: $#
   echo -e $USAGE
   exit
fi

InFile="${1}"
SingCat="${2}"
Clean_file="${3}"
Error_file="${4}"

# Error file...
ERRDIR="$MMHOME/error"

## Get external directory path...
(
 sqlplus -s ${UP} <<-ENDSQL
 SET HEADING OFF FEEDBACK OFF VERIFY OFF SHOWMODE OFF
 SET PAGESIZE 0 LINESIZE 550 SQLPROMPT "" ECHO OFF TERMOUT OFF
 select directory_path from dba_directories where directory_name = 'WD_INTERFACE_DATA';
 QUIT;
ENDSQL
) | read WD_INTERFACE_DATA

## Inbound Archive folder...
INARCH=${WD_INTERFACE_DATA}"/../../inbound/archive/dsi"

Parse ()
{
  ## get dates in the right formats...
  DT=`date +"%Y%m%d_%H%M%S`

  ## export filenames so that perl can read thos evariables...
  export eComInFile="${1}"
  export GoodFile="${2}_${DT}.csv"
  export BadFile="${3}_${DT}.csv"

  ## ======================================================================================================
  /usr/bin/perl -w <<-'__ENDPERL__'

  ## print $ENV{eComInFile}."\n" ;

  open BADFILE, ">", "$ENV{BadFile}" or die "Cannot open $ENV{BadFile} file - $!" ;
  open GOODFILE, ">", "$ENV{GoodFile}" or die "Cannot open $ENV{GoodFile} file - $!" ;

  ## sort infile by keys - class/vendor/style and assign to 2D array...
  @InArr = `cat $ENV{eComInFile} | sort --field-separator=',' --key=4 --key=6 --key=7` ;

  for (@InArr)
  {
      my @WdEcomItmErr =  split(/,/, $_) ;
      ## print "DEBUG: ".$WdEcomItmErr[3]."-".$WdEcomItmErr[5]."-".$WdEcomItmErr[6]."-".$WdEcomItmErr[53] ;

      ## Only write data records - no headers...by checking if 2nd field is numeric..
      if ( $WdEcomItmErr[1] =~ /^\d+$/ )
      {
         ## Assign composite key to local variable...
         my $RecKey = $WdEcomItmErr[3]."-".$WdEcomItmErr[5]."-".$WdEcomItmErr[6] ;
   
         ## Define a hash-array of arrays and assing record to it....
         push @{$AllHash{$RecKey}}, [ $_ ] ;
   
         ## Define another hash-array of arrays and only write errors to it...
         if ($_ !~ m/Error Free Record/i)
         {
            push @{$ErrHash{$RecKey}}, [ $_ ] ;
         }
      }
  }
  
  ## Initialize flag..
  $found = 0 ;

  for (sort keys %AllHash)
  {
     ## print "DEBUG: key = $_\n" ;
     $k = $_ ;

     ## find matching key in error array, when found write out contents to an error file...
     for (sort keys %ErrHash)
     {
        ## print "DEBUG: error-key = $_\n" ;
        if ($_ eq $k)
        {
          ## set flag and exit loop..
          $found = 1 ;
          last ;
        }
     }
  
     if ($found == 1)
     {
        foreach $p  (@{$AllHash{$_}})
        {
           ## write records associated with error-key to bad-file...
           print BADFILE @$p[0] ;

           ######## BEGIN COMMENTS>>>>
           ######## I have commented out this section in case we decide to have clean data for the error-table upload too
           ######## currently we clean the data in the MERGE
           #### my @bad_arr = split(/,/, @$p[0]) ;

           ## strip out quotes and underscores from the selling channel field..
           #### $bad_arr[0] =~ s/["_]//g ;
           ## print "DEBUG: $bad_arr[0] \n" ;
           
           #### print  BADFILE "$bad_arr[0],$bad_arr[1],$bad_arr[2],$bad_arr[3],$bad_arr[4],$bad_arr[5],$bad_arr[6],$bad_arr[7],$bad_arr[8],$bad_arr[9]," ;
           #### print  BADFILE "$bad_arr[10],$bad_arr[11],$bad_arr[12],$bad_arr[13],$bad_arr[14],$bad_arr[15],$bad_arr[16],$bad_arr[17],$bad_arr[18],$bad_arr[19]," ;
           #### print  BADFILE "$bad_arr[20],$bad_arr[21],$bad_arr[22],$bad_arr[23],$bad_arr[24],$bad_arr[25],$bad_arr[26],$bad_arr[27],$bad_arr[28],$bad_arr[29]," ;
           #### print  BADFILE "$bad_arr[30],$bad_arr[31],$bad_arr[32],$bad_arr[33],$bad_arr[34],$bad_arr[35],$bad_arr[36],$bad_arr[37],$bad_arr[38],$bad_arr[39]," ;
           #### print  BADFILE "$bad_arr[40],$bad_arr[41],$bad_arr[42],$bad_arr[43],$bad_arr[44],$bad_arr[45],$bad_arr[46],$bad_arr[47],$bad_arr[48],$bad_arr[49]," ;
           #### print  BADFILE "$bad_arr[50],$bad_arr[51],$bad_arr[52],\n" ;
           ######## END COMMENTS>>>>

        }

        ## reset flag back to 0
        $found = 0 ;
     }
     else
     {
        foreach $p  (@{$AllHash{$_}})
        {
           my @good_arr = split(/,/, @$p[0]) ;
            
           ## strip out quotes and underscores..
           $good_arr[0] =~ s/["_]//g ;
           
           ## write records associated with key with no errors to good-file...
           print  GOODFILE "$good_arr[0],$good_arr[1],$good_arr[2],$good_arr[3],$good_arr[4],$good_arr[5],$good_arr[6],$good_arr[7],$good_arr[8],$good_arr[9]," ;
           print  GOODFILE "$good_arr[10],$good_arr[11],$good_arr[12],$good_arr[13],$good_arr[14],$good_arr[15],$good_arr[16],$good_arr[17],$good_arr[18],$good_arr[19]," ;
           print  GOODFILE "$good_arr[20],$good_arr[21],$good_arr[22],$good_arr[23],$good_arr[24],$good_arr[25],$good_arr[26],$good_arr[27],$good_arr[28],$good_arr[29]," ;
           print  GOODFILE "$good_arr[30],$good_arr[31],$good_arr[32],$good_arr[33],$good_arr[34],$good_arr[35],$good_arr[36],$good_arr[37],$good_arr[38],$good_arr[39]," ;
           print  GOODFILE "$good_arr[40],$good_arr[41],$good_arr[42],$good_arr[43],$good_arr[44],$good_arr[45],$good_arr[46],$good_arr[47],$good_arr[48],$good_arr[49]," ;
           print  GOODFILE "$good_arr[50],$good_arr[51],$good_arr[52],\n" ;
        }
     }
  
  }
__ENDPERL__

  ## ======================================================================================================

} ## end Parse()

if [ ! -f ${InFile}* ]
then
   echo "No ${InFile} Files to process today"
   exit
fi

## parse out file paths...
INDIR="${InFile%/*}"
CLNDIR="${Clean_file%/*}"
BADDIR="${Error_file%/*}"

## parse out filenames..
INFILE="`basename ${InFile}`"
CLNFILE="`basename ${Clean_file}`"
ERRFILE="`basename ${Error_file}`"

## count no of files..
FileCnt=`ls -1 ${InFile}* | wc -l`

case ${SingCat} in
           C)
                   ## remove any old files from foder..
                   rm -f ${ERRDIR}/${INFILE%.*}* ${ERRDIR}/${CLNFILE}* ${ERRDIR}/${ERRFILE}* 2>&1

                   CatFile="${ERRDIR}/${INFILE%.*}_CAT.csv"
                   ## concat all the files..
                   cat ${InFile}* | grep -v "Selling Channel,Dept" > ${CatFile} 2>&1

                   if [ ! -s "${CatFile}" ] 2>&1
                   then
                      echo "Input files (${InFile}) are empty...check files"
                      rm -f ${CatFile} >/dev/null 2>&1
                      exit
                   fi

                   ## Count total records - don't include headers..
                   InRecCnt=`awk -F, '{print $2}' ${CatFile} | egrep '^[0-9]+$' | wc -l` >/dev/null 2>&1
                   InRecCnt=$(($InRecCnt))

                   Parse ${CatFile} ${ERRDIR}/${CLNFILE} ${ERRDIR}/${ERRFILE} 2>&1
                   if [ $? -ne 0 ]
                   then
                      echo "Error while parsing file ${CatFile} - check logfile.."
                      exit 1
                   else
                      echo "Script ran successfully.."
                   fi

                   if [ ! -s "${GoodFile}" ]
                   then
                      echo "No `basename ${GoodFile}` clean-file for DSI was created since input file only had errors..."
                      rm -f ${GoodFile} >/dev/null 2>&1
                   else
                      chmod 766 ${GoodFile} >/dev/null 2>&1
                      ClnFileCnt=`cat ${GoodFile} | wc -l`
                      OutRecCnt=$(($ClnFileCnt))
                   fi

                   if [ ! -s "${BadFile}" ]
                   then
                      echo "No `basename ${BadFile}` error-file was created since the input file was error-free..."
                      rm -f ${BadFile} >/dev/null 2>&1
                   else
                      chmod 766 ${BadFile} >/dev/null 2>&1
                      ErrFileCnt=`cat ${BadFile} | wc -l`
                      OutRecCnt=$(($OutRecCnt+$ErrFileCnt))
                   fi
                   
                   if [ ${InRecCnt} = ${OutRecCnt} ]
                   then
                      echo "DEBUG: input-file count ${InRecCnt} = total output file count of clean & bad recs (${OutRecCnt})"
                      rm -f ${CatFile} >/dev/null 2>&1
                      mv ${BadFile} ${BADDIR}/ >/dev/null 2>&1
                      mv ${GoodFile} ${CLNDIR}/ >/dev/null 2>&1
                      mv ${InFile}* ${INARCH}/ >/dev/null 2>&1
                   fi   

                   ;;

           S)
                   ## remove any old files from foder..
                   rm -f ${ERRDIR}/${CLNFILE}* ${ERRDIR}/${ERRFILE}* 2>&1

                   ## Initialize counts...
                   let InRecCnt=0
                   let TotInRecCnt=0
                   let ClnFileCnt=0
                   let OutRecCnt=0

                   for SingFile in `ls -1 ${InFile}*`
                   do
                      if [ -s "${SingFile}" ] 2>&1
                      then
                         ## Count total records - don't include headers..
                         InRecCnt=`awk -F, '{print $2}' ${SingFile} | egrep '^[0-9]+$' | wc -l` >/dev/null 2>&1
                         TotInRecCnt=$(($TotInRecCnt+$InRecCnt))

                         Parse ${SingFile} ${ERRDIR}/${CLNFILE} ${ERRDIR}/${ERRFILE} 2>&1
                         if [ $? -ne 0 ]
                         then
                            echo "Error while parsing file ${SingFile} - check logfile.."
                            exit 1
                         else
                            echo "Script ran successfully and processed ${SingFile} file.."
                         fi

                         if [ ! -s "${GoodFile}" ]
                         then
                            echo "No `basename ${GoodFile}` clean-file for DSI was created since input file only had errors..."
                            rm -f ${GoodFile} >/dev/null 2>&1
                         else
                            chmod 766 ${GoodFile} 2>&1
                            ClnFileCnt=`cat ${GoodFile} | wc -l`
                            OutRecCnt=$(($OutRecCnt+$ClnFileCnt))
                         fi

                         if [ ! -s "${BadFile}" ]
                         then
                            echo "No `basename ${BadFile}` error-file was created since the input file was error-free..."
                            rm -f ${BadFile} >/dev/null 2>&1
                         else
                            chmod 766 ${BadFile} >/dev/null 2>&1
                            ErrFileCnt=`cat ${BadFile} | wc -l`
                            OutRecCnt=$(($OutRecCnt+$ErrFileCnt))
                         fi

                         sleep 1
                      fi
                   done

                   echo "DEBUG: Total input-file count (${TotInRecCnt}) = total output-file/s count of clean & bad recs (${OutRecCnt})"
                   if [ ${TotInRecCnt} = ${OutRecCnt} ]
                   then
                      mv ${ERRDIR}/${ERRFILE}* ${BADDIR}/ >/dev/null 2>&1
                      mv ${ERRDIR}/${CLNFILE}* ${CLNDIR}/ >/dev/null 2>&1
                      mv ${InFile}* ${INARCH}/ >/dev/null 2>&1
                   fi

                   ;;
          *)
                   echo
                   echo "Wrong SingCat flag - can either be C (concat) or S (single)!!"
                   echo
                   echo -e ${USAGE}
                   exit
                   ;;
esac


echo "END: $PROGRAM: `date`" | tee -a ${LOG}/${logfile}
