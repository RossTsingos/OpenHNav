#!/bin/ksh

##
## Path setup:
##

VMOPTIONS="$VMOPTIONS -DNoTraceClient=true"

## Java path setup:
export JAVA_HOME=/j9
export PATH=$JAVA_HOME/bin:$PATH

## TODO brauchen wir den TIMELOGGER ?
## Benchmark time logger:
TIMELOGGER=/usr/apps/bench/TimeLogger

##
## JVM general setup:
##

## Setup library paths for Java generally, J9 and system:
export LD_LIBRARY_PATH=.:/proc/boot:/lib:/lib/dll:/usr/lib:/usr/lib/dll:$JAVA_HOME/bin:/lsd
export EMP_PARAMS="xres=800,yres=480,disp=lvds,head=1,edid=/lsd/audi800x480_B2.edid"

VMOPTIONS="$VMOPTIONS -Djava.library.path=$LD_LIBRARY_PATH"
VMOPTIONS="$VMOPTIONS -Dcom.ibm.oti.vm.bootstrap.library.path=$LD_LIBRARY_PATH"

## JVM memory management parameters:
VMOPTIONS="$VMOPTIONS -Xmca8k -Xmco8k -Xmo16384k -Xmoi0 -Xmn512k -Xmx18432k"

##
## HMI framework setup:
##

(sleep 120 && route add default 10.0.96.1) &

## enable use of Iconextractor DSI
VMOPTIONS="$VMOPTIONS -DUseIconExtractor"

## configure Benchmark logging to slog
VMOPTIONS="$VMOPTIONS -DSLOG=Ext.Benchmark=3"

## disable trace client connection
#
# depending on trace scope setting the trace client connection can have a severe performance impact
# for all profiling activities, the trace client connection should be disabled
#
VMOPTIONS="$VMOPTIONS -DNoTraceClient=true"

## TMC specific settings
VMOPTIONS="$VMOPTIONS -DNoTmcReadOut"
VMOPTIONS="$VMOPTIONS -DTmcWindowSize=15"

##
## JDSI specific settings:
##

VMOPTIONS="$VMOPTIONS -Djdsi.3SoftOSGi=true"
VMOPTIONS="$VMOPTIONS -Ddsi.debuglevel=2"
VMOPTIONS="$VMOPTIONS -Djdsi.noDispatcher"
VMOPTIONS="$VMOPTIONS -Ddsi.channel.priority=+1"
VMOPTIONS="$VMOPTIONS -Ddsi.decoder.priority=+1"
VMOPTIONS="$VMOPTIONS -Ddsi.maxPacketLength=16384"
VMOPTIONS="$VMOPTIONS -Ddsi.channel=msgpassing"

##
## Graphic adapter specific setup:
##
VMOPTIONS="$VMOPTIONS -Dshowcombi=true"

##
## Green engineering screens setup:
##

## definition directory for green engineering screens:
VMOPTIONS="$VMOPTIONS -Dde.audi.tghu.engineering.base_dir=/HBpersistence/engdefs"

## images reside in file-system
VMOPTIONS="$VMOPTIONS -DImageRoot=/lsd/images"

##
## Launch J9
##

## TODO brauchen wir den TIMELOGGER ?
$TIMELOGGER "Before J9 start"
j9 $VMOPTIONS -jxe:/lsd/lsd.jxe
ÿÿÿ