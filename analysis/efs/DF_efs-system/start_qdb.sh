#!/bin/ksh
test -a /HBpersistence/rm_qdb_backup_flag && { dinit -hq /dev/hd0t187.1;rm /HBpersistence/rm_qdb_backup_flag; }
if-test -n -f /HBpersistence/proper_shutdown dinit -hq /dev/hd0t187.1
rm -f /HBpersistence/proper_shutdown
/usr/sbin/qdb -c /etc/qdb.cfg -Otempstore=/fs/tmpfs -Rset &

ÿ