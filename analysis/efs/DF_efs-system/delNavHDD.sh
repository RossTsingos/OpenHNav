echo "delNavHDD.sh v2008-04-14"
echo "starting navigation partition reinit..."

if [ -e "/mnt/nav" ]; then

  echo "stopping application..."
  slay -9 MMI3GApplication

  # unmount SDS iso, otherwise mv may hang
  if [ -e "/mnt/nav/SDS" ]; then
    umount -f /mnt/nav/SDS
  fi
  
  if [ -e "/SDS" ]; then
    umount -f /SDS
  fi

  umount -f /mnt/nav
 
fi

mkqnx6fs -q /dev/hd0t77
  
echo "please reboot to read new initialized partition"
echo "afterwards install navigation database"   
