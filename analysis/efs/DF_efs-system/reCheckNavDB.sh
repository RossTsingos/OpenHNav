echo "reCheckNavDB.sh v2008-01-12"

if [ -e "/mnt/nav/db" ]; then
   if [ -e "/database/acios_db.ini" ]; then
      echo "remove existing configuration..."
      rm /database/acios_db.ini
   fi
   
   if [ -e "/HBpersistence/navi/do_check.txt" ]; then
      echo "database checking is enabled"
   else
      echo "database checking is not enabled"
   fi
   
   if [ -e "/HBpersistence/navi/crc_check.txt" ]; then
      echo "database crc checking is enabled"
   else
      echo "database crc checking is not enabled"
   fi
   
   echo "please reboot system"
else
   echo "/mnt/nav/db not found - no database to check"
fi
ÿÿÿ