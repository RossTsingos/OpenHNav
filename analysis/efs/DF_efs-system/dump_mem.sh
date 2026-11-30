#!/bin/sh
timestamp=$(getTime)
echo [${1}] begin memory statistics at ${timestamp}

showmem -P
pidin in
slay -s SIGHUP MMI3GApplication
slay -s SIGHUP MMI3GRoot

sleep 1

echo [${1}] end memory statistics at ${timestamp}
ÿÿÿ