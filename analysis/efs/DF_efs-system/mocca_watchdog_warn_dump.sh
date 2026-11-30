#!/bin/sh

if [[ -e /dev/shmem/warn-dump-busy.marker ]]
then
	echo INFO: mocca_watchdog_warn_dump.sh already running
else
	echo warn dump busy > /dev/shmem/warn-dump-busy.marker
	
	echo INFO: mocca_watchdog_warn_dump.sh started
	
	hbhogs
	pidin -F '%a %b %N %p %J %B %80h'
	
	rm /dev/shmem/warn-dump-busy.marker
fi
ÿ