echo "removeNavDB.sh v2008-01-03"
echo "starting navigation database removal..."

if [ -e "/mnt/nav" ]; then

  if [ -e "/mnt/nav/db" ]; then
     echo "stopping application..."
     slay -9 MMI3GApplication
     slay -9 MMI3GRoot
   
     echo "mounting partition read/write..."
     mount -u /mnt/nav
     
     echo "checking filesystem (may take some minutes)..."
     chkfsys -Pq /mnt/nav
     
     echo "remove navigation database..."
     cd /mnt/nav
     
     # unmount SDS iso, otherwise rm may hang
     umount /mnt/nav/SDS
     umount /SDS
     
     # remove navigation database
     rm -rf ./db
     
     echo "please reboot system"
  else
     echo "/mnt/nav/db not found - no database to remove"
  fi
else
  echo "/mnt/nav not available - no database to remove"
fi
ÿ