echo "Starting to restore calibration files from /HBpersistence/calibration"

if [ -d "/HBpersistence/calibration" ]; then 
	cp -r /HBpersistence/calibration/* /flash
	echo "finished - please reboot"
else
   echo "no backup of calibration info found"
fi
ÿÿ