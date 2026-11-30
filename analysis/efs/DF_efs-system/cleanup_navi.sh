#!/bin/ksh

print "[>>> cleanup_navi <<<]" 

if [ -e /tmp/clear_nobss ]; then
   print "clearing nobss"
   rm /nobss/*.swap
   rm /tmp/clear_nobss
fi
print "cleanup navi done" 
exit 0 
ÿÿÿ