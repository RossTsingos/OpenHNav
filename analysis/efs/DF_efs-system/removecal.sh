echo "Starting to remove and backup calibration"
echo "Moving calibration to /HBpersistence/calibration"

if [ -d "/HBpersistence/calibration" ]; then 
  rm -rf /HBpersistence/calibration
fi
mkdir /HBpersistence/calibration
mv /flash/* /HBpersistence/calibration
echo "finished"
ÿ