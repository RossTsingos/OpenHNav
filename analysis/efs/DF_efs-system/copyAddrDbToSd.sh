
echo Try to copy addressbook to SD-Card
echo

mount -uw /fs/sd*

cp -V /HBpersistence/addressbook.* /fs/sd*

cp -V /HBpersistence/oadb.* /fs/sd*

mount -ur /fs/sd*

echo 
echo ... done
ÿÿ