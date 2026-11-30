echo Try to copy telefonbook to SD-Card
echo

mount -uw /fs/sd*

cp -V /tmp/address.adl /fs/sd*

mount -ur /fs/sd*

echo 
echo ... done
