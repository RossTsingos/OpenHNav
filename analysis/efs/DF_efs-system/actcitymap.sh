echo "activating citymap..."

if [ -f "/lsd/lsd_cm.sh" ]; then 
cp /lsd/lsd_cm.sh /lsd/lsd.sh
echo "...done, please restart."
else
echo "lsd_cm.sh not found."
fi
ÿÿ