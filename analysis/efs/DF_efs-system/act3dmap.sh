echo "activating 3dmap..."

if [ -f "/lsd/lsd_3d.sh" ]; then 
cp /lsd/lsd_3d.sh /lsd/lsd.sh
echo "...done, please restart."
else
echo "lsd_3d.sh not found."
fi

ÿÿÿ