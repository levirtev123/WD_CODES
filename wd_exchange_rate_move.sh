#!/bin/ksh
#===========================================================================================================
#
#  Script name:		WD_EXCHANGE_RATE_MOVE                                                                            
#  Created by:		Jeff Charlesworth
#  Date Created:		10/01/2008
#  
#  Purpose:			This script moves the most recent exchange rate file to wd_FI076_currency_rates.dat and
#                                        then deletes all exchange rate files.
#  
#  Usage:			wd_exchange_rate_move 
#
#  Mod History             	By		     		Change Date     		Change Description     
#  				Jeff Charleswoth		10/24/2008		Added chmod statement to change permissions.
#  
# 
#  
# ===========================================================================================================
#
#
#

#to_filename=/u02/interfaces/external/data/wd_FI076_currency_rates.dat 
#cd /u02/interfaces/inbound/sap

to_filename=$1
from_file=$2

cd $from_file					# Change current directory to where the input is.


# Determine the most recent file in the directory, set to file_to_move
file_to_move=`ls -t1 EXCHANGE_RATE_25648* 2>/dev/null | head -1` 

if [[ -z $file_to_move ]] then 					# Are there files to be processed
	echo =====================================================================
	echo ERROR -  Could not find file EXCHANGE_RATE_25648
	echo =====================================================================
	exit 1
fi
 
echo "Files to copy and remove $file_to_move" 

cp $file_to_move $to_filename					# Move the file
err=$?

if  [ $err -ne 0 ]; then						#   Did file move with no errors 
	echo =====================================================================
	echo Could not move file to $to_filename  
	echo =====================================================================
	exit 1
fi

echo =====================================================================
echo File move complete from $file_to_name   to  $to_filename
echo =====================================================================

rm EXCHANGE_RATE_25648*							#  Delete all exchange_rate files
err=$?

if  [ $err -ne 0 ]; then						#   Were files deleted with no errors 
	echo =====================================================================
	echo Could not delete $file_to_move files  
	echo =====================================================================
	exit 1
fi

echo =====================================================================
echo "exchange_rate files deleted from interfaces/inbound/sap"
echo =====================================================================

chmod 664 $to_filename                        	#  Change permisions to move the file
if  [ $err -ne 0 ]; then						#   Did chmod work
	echo =====================================================================
	echo Could not change permissions for file $to_filename  
	echo =====================================================================
	exit 1
fi

echo "End   wd_exchange_rate_move.sh"
exit $err
