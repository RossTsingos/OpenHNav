echo "removeBoardbook.sh v2008-01-14"
echo "starting removal of old non-ISO boardbook ..."

cd /mnt/mediadisk

if [ -e "boardbook" ]; then
  echo "deleting boardbook-directory..."
  mount -u -w /mnt/mediadisk
  rm -rf boardbook
  mount -u -r /mnt/mediadisk
  echo "finished."
else 
  echo "no old non-ISO boardbook to remove"      
fi

