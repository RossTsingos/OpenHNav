#!/bin/ksh

# slaying the checkPersistence tool, this is needed because under certain
# conditions the system is shut down very shortly after startup. When the
# devf-generic is terminated before checkPersistence checked the flash partitions
# it will try to format (which isn't working, because the flash driver is 
# available anymore)

slay checkPersistence

flashctl -p /dev/fs0 -x

echo shutdown_flash_done > /tmp/shutdown_flash_done
ÿ