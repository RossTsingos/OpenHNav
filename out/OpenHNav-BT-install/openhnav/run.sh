#!/bin/ksh
# =============================================================================
# OpenHNav - native Bluetooth audio (A2DP sink + AVRCP controller) for
# Audi MMI 3G High (HNav, main unit 9308). Install, or uninstall when an empty
# file named UNINSTALL is at the root of the SD card.
#
# Changes it makes (and nothing else):
#   1. /HBpersistence/OpenHNav/        new folder: patched pss.cfg, backups, flag
#   2. /HBpersistence/startUsrPssBss.sh  factory hook, read by PSSBSSProcess.sh
#   3. /mnt/efs-system/lsd/lsd.sh       ONE line added before the j9 launch:
#        [ -f /HBpersistence/OpenHNav/bt_media_on ] && VMOPTIONS=... # OpenHNav-BT
#      It does nothing unless that flag file exists.
# Only factory tools are used. Every file written is cksum-verified. Safe to
# run more than once. Log: openhnav/log.txt on the card.
# Generated values (filled in by tools/build_bt_card.py):
#   PSS_FACTORY  4068508684 19395
#   PSS_V1..V5   611363156 19395 / 2121987951 19395 / 3267134558 19457 / 2146704169 19457 / 1361081605 19451
#   HOOK_SUM     388587596 2618
# =============================================================================

VERSION=0.10.0
R=${OPENHNAV_TEST_ROOT:-}         # empty on the car; a fake root in tests

SD=$1
[ -n "$SD" ] && [ -d "$SD" ] || SD=$(cd "${0%/*}/.." && pwd)
CARD=$SD/openhnav
LOG=$CARD/log.txt
STAMP=$(date +%Y%m%d-%H%M%S 2>/dev/null); [ -n "$STAMP" ] || STAMP=run$$
BK=$CARD/backup/$STAMP

PSS_FACTORY="4068508684 19395"
PSS_V1="611363156 19395"; PSS_V2="2121987951 19395"; PSS_V3="3267134558 19457"; PSS_V4="2146704169 19457"; PSS_V5="1361081605 19451"
HOOK_SUM="388587596 2618"
CLEAN_SUM="1036610775 1072"   # one-shot cleanup hook installed by UNINSTALL
OLD_HOOK_SUMS="3816835018 968,939166359 1629,3207053502 1619,2418377501 1790,2635454293 1879,2078068311 2478,1836313794 2550"   # earlier OpenHNav hooks, replaced on install

PERSIST=$R/HBpersistence
MYDIR=$PERSIST/OpenHNav
HOOK=$PERSIST/startUsrPssBss.sh
PSS_LIVE=$R/mnt/sss/general/pss.cfg
EFS=$R/mnt/efs-system
LSD=$EFS/lsd/lsd.sh
FLAG=/HBpersistence/OpenHNav/bt_media_on
MARK='# OpenHNav-BT'
INSERT="[ -f $FLAG ] && VMOPTIONS=\"\$VMOPTIONS -Dmedia.config.bt=installed\" $MARK"

ERR=0
log()  { echo "$*" >> "$LOG"; echo "$*"; }
bad()  { log "   ERROR: $*"; ERR=$((ERR + 1)); }
sum()  { cksum "$1" 2>/dev/null | { read -r a b c && echo "$a $b"; }; }
# QNX grep rejects an empty pattern, so count every line as "lines without
# a string that never occurs" (car run 2026-11-30: grep -c '' printed nothing)
nlines() { grep -c -v 'x9q#OpenHNav#none' "$1" 2>/dev/null; }
# ours_old FILE: FILE is an earlier OpenHNav hook
ours_old() {
    s=$(sum "$1"); oifs=$IFS; IFS=,
    for o in $OLD_HOOK_SUMS; do
        [ "$o" = "$s" ] && { IFS=$oifs; return 0; }
    done
    IFS=$oifs; return 1
}
# tail_last FILE: last line of FILE (no tail on the unit)
tail_last() { x=""; while IFS= read -r y; do x=$y; done < "$1"; echo "$x"; }
nmark()  { grep -c "$MARK" "$1" 2>/dev/null; }

# put SRC DST MODE EXPECTED-SUM: copy beside DST, verify, rename into place.
# MODE "-" keeps SRC's mode (QNX cp preserves permissions by default).
put() {
    rm -f "$2.new"
    cp "$1" "$2.new" || { rm -f "$2.new"; return 1; }
    [ "$3" = "-" ] || chmod "$3" "$2.new" || { rm -f "$2.new"; return 1; }
    [ "$(sum "$2.new")" = "$4" ] || { rm -f "$2.new"; return 1; }
    mv -f "$2.new" "$2" || return 1
    [ "$(sum "$2")" = "$4" ]
}

# --- Status screen ------------------------------------------------------------
# showScreen is the MMI3G-Toolkit / green-menu-activator binary already run on
# this car (sha256 033174eb..., pinned by the builder). It only draws a PNG
# and waits for a key; it is copied to /tmp because FAT has no exec bit.
SS=${OPENHNAV_TEST_SS:-/tmp/openhnav_showScreen}
SSPID=""
if [ -z "$OPENHNAV_TEST_SS" ] && [ -f "$CARD/bin/showScreen" ]; then
    cp "$CARD/bin/showScreen" $SS 2>/dev/null && chmod 755 $SS 2>/dev/null
fi
screen() {   # screen NAME: replace whatever status screen is up
    if [ -n "$SSPID" ]; then kill $SSPID 2>/dev/null; sleep 1; fi
    SSPID=""
    [ -x "$SS" ] && [ -f "$CARD/screens/$1.png" ] || return 0
    "$SS" "$CARD/screens/$1.png" >/dev/null 2>&1 &
    SSPID=$!
}

efs_rw() { mount -uw $R/mnt/efs-system 2>>"$LOG" || [ -n "$R" ]; }
efs_ro() { sync 2>/dev/null; mount -ur $R/mnt/efs-system 2>/dev/null; :; }

finish() {
    sync 2>/dev/null
    if [ $ERR -eq 0 ]; then log "RESULT: OK"; else log "RESULT: FAILED ($ERR error(s))"; fi
    log "Remove the card, then restart the MMI: hold MENU + rotary knob + top-right soft key."
    log "======================================================================"
    sync 2>/dev/null
    if [ $ERR -eq 0 ]; then screen ${MODE:-install}_done; else screen failed; fi
    exit $ERR
}

# mkdir -p failed on the car's SD card (2026-11-30): create one level at a time
[ -d "$CARD/backup" ] || mkdir "$CARD/backup" 2>>"$LOG"
[ -d "$BK" ] || mkdir "$BK" 2>>"$LOG"
[ -d "$BK" ] || BK=$CARD
log "======================================================================"
log " OpenHNav Bluetooth audio card $VERSION   $(date)"
log "======================================================================"

# --- Guard: only main unit 9308 (MMI 3G High) ------------------------------
if [ ! -e $R/etc/pci-3g_9308.cfg ]; then
    bad "this is not an MMI 3G High 9308 main unit: nothing changed"; finish
fi
log "Unit    : 9308 (MMI 3G High)"
log "Train   : $(cat $R/dev/shmem/sw_trainname.txt 2>/dev/null)"
MODE=install; [ -f "$SD/UNINSTALL" ] || [ -f "$SD/UNINSTALL.txt" ] && MODE=uninstall
log "Mode    : $MODE"
screen ${MODE}_running
sleep 3                     # long enough to read, even on a fast run

# --- Baseline snapshot to the card (read-only) ----------------------------
log ""; log ">> snapshot -> $BK"
cp $PSS_LIVE "$BK/pss.cfg.live" 2>/dev/null
cp $LSD "$BK/lsd.sh.live" 2>/dev/null
[ -f $HOOK ] && cp $HOOK "$BK/startUsrPssBss.sh.live"
ls -la $PERSIST/ > "$BK/HBpersistence.ls" 2>&1
pidin > "$BK/pidin.txt" 2>&1
mount > "$BK/mount.txt" 2>&1
df -k > "$BK/df.txt" 2>&1
# Bluetooth diagnostics (read-only): hook log, failure count, system log,
# crash cores and error logs
for f in pssbss.log pssbss.log.old fails; do
    [ -f $MYDIR/$f ] && cp $MYDIR/$f "$BK/$f"
done
sloginfo > "$BK/sloginfo.txt" 2>&1
# Bluetooth device list (contains pairing data: kept on the card, never in git)
for f in bss.ddb bss.bak; do
    [ -f $PERSIST/$f ] && cp $PERSIST/$f "$BK/$f"
done
# corrupted history records: a 17-character address followed directly by a
# letter or '@' instead of its terminator (seen on the car: '...C5tA2DP_SOURCE')
BADADDR='[0-9A-F][0-9A-F]:[0-9A-F][0-9A-F]:[0-9A-F][0-9A-F]:[0-9A-F][0-9A-F]:[0-9A-F][0-9A-F]:[0-9A-F][0-9A-F][A-Za-z@]'
log "   history      : $( [ -f $PERSIST/bss.ddb ] && grep -c "$BADADDR" $PERSIST/bss.ddb 2>&1 || echo 'no bss.ddb') corrupted record line(s) in bss.ddb"
# Bluetooth stack message trace (v3 writes it to the RAM disk)
for f in $R/fs/tmpfs/pss_trace*; do
    [ -f "$f" ] && cp "$f" "$BK/" 2>>"$LOG"
done
ls -la $R/fs/tmpfs/ $R/tmp/ > "$BK/tmpfs.ls" 2>&1   # where trace files really landed
log "   bt trace     : $(ls $R/fs/tmpfs/ 2>/dev/null | grep -c pss_trace) file(s) on /fs/tmpfs"
ls -la $PERSIST/core/ $PERSIST/errlog/ > "$BK/core_errlog.ls" 2>&1
for f in $PERSIST/core/* $PERSIST/errlog/*; do
    case "$f" in *'*') continue ;; esac
    [ -f "$f" ] && cp "$f" "$BK/" 2>>"$LOG"
done
if [ -f $MYDIR/pssbss.log ]; then
    log "   bt log (variant history):"
    while IFS= read -r x; do log "      $x"; done < $MYDIR/pssbss.log
else
    log "   bt log       : none"
fi
log "   bt failures  : $(cat $MYDIR/fails 2>/dev/null || echo 0)"
log "   PSSBSSProcess: $(pidin 2>/dev/null | grep -c PSSBSS) thread(s) running now"
log "   pss.cfg live : $(sum $PSS_LIVE)   (factory $PSS_FACTORY)"
log "   lsd.sh  live : $(sum $LSD)   lines=$(nlines $LSD) ours=$(nmark $LSD)"
log "   hook         : $( [ -f $HOOK ] && sum $HOOK || echo absent)"

mount -uw $R/mnt/efs-persist 2>/dev/null

# =============================================================================
if [ "$MODE" = "install" ]; then
# =============================================================================
    [ -d $MYDIR ] || mkdir $MYDIR 2>>"$LOG" || { bad "cannot create $MYDIR"; finish; }

    # --- Gate 1: Bluetooth profiles (pss.cfg via the factory hook) --------
    log ""; log ">> gate 1: A2DP_SINK + AVRCP_CONTROLLER (startUsrPssBss.sh hook)"
    if [ -f $HOOK ] && [ "$(sum $HOOK)" != "$HOOK_SUM" ] && [ "$(sum $HOOK)" != "$CLEAN_SUM" ] && ! ours_old $HOOK; then
        bad "a different $HOOK already exists (saved to card); gate 1 left alone"
    elif [ "$(sum $PSS_LIVE)" != "$PSS_FACTORY" ]; then
        bad "live pss.cfg is not the factory file this card was built for (saved to card); gate 1 left alone"
    else
        rm -f $MYDIR/pss.cfg      # single config of v0.1-v0.3
        if put "$CARD/payload/pss_v1.cfg" $MYDIR/pss_v1.cfg 644 "$PSS_V1" &&
           put "$CARD/payload/pss_v2.cfg" $MYDIR/pss_v2.cfg 644 "$PSS_V2" &&
           put "$CARD/payload/pss_v3.cfg" $MYDIR/pss_v3.cfg 644 "$PSS_V3" &&
           put "$CARD/payload/pss_v4.cfg" $MYDIR/pss_v4.cfg 644 "$PSS_V4" &&
           put "$CARD/payload/pss_v5.cfg" $MYDIR/pss_v5.cfg 644 "$PSS_V5" &&
           put "$CARD/payload/startUsrPssBss.sh" $HOOK 755 "$HOOK_SUM"; then
            log "   installed: $MYDIR/pss_v1..v3.cfg and $HOOK (v5 = audio only, no handsfree, first; then v2, v1, stock)"
        else
            rm -f $HOOK $MYDIR/pss_v1.cfg $MYDIR/pss_v2.cfg $MYDIR/pss_v3.cfg $MYDIR/pss_v4.cfg $MYDIR/pss_v5.cfg
            bad "copy/verify failed; gate 1 removed again"
        fi
    fi

    # --- Gate 2: HMI media menu (one guarded line in lsd.sh) --------------
    log ""; log ">> gate 2: -Dmedia.config.bt=installed (lsd.sh)"
    if [ "$(nmark $LSD)" = "1" ]; then
        log "   already present in lsd.sh"
    elif [ "$(grep -c '^j9 ' $LSD)" != "1" ]; then
        bad "lsd.sh does not have exactly one 'j9 ' launch line; gate 2 left alone"
    else
        [ -f $MYDIR/lsd.sh.orig ] || cp $LSD $MYDIR/lsd.sh.orig
        TMP=$MYDIR/lsd.sh.work; rm -f $TMP; cp $LSD $TMP
        # copy line by line, adding ours before the j9 launch; a last line
        # without a newline (lsd.sh ends in flash padding) is kept as it is
        {
            while IFS= read -r l; do
                case "$l" in "j9 "*) print -r -- "$INSERT" ;; esac
                print -r -- "$l"
            done
            [ -n "$l" ] && print -rn -- "$l"
        } < $LSD > $TMP
        old=$(nlines $LSD); new=$(nlines $TMP)
        if [ "$new" != "$((old + 1))" ] || [ "$(nmark $TMP)" != "1" ] || [ "$(grep -c '^j9 ' $TMP)" != "1" ] || ! /bin/ksh -n $TMP 2>>"$LOG"; then
            bad "edited lsd.sh failed its check (lines $old -> $new); lsd.sh not changed"
        elif ! efs_rw; then
            bad "cannot remount /mnt/efs-system read-write; lsd.sh not changed"
        else
            WANT=$(sum $TMP)
            if put $TMP $LSD - "$WANT"; then
                log "   lsd.sh updated (lines $old -> $new), original kept at $MYDIR/lsd.sh.orig"
            else
                cp $MYDIR/lsd.sh.orig $LSD.new && mv -f $LSD.new $LSD
                bad "writing lsd.sh failed; original put back ($(sum $LSD))"
            fi
            efs_ro
        fi
        rm -f $TMP
    fi
    rm -f $MYDIR/fails && log "   Bluetooth failure count cleared (fresh attempt)"
    if [ -f "$SD/RESET_BT_HISTORY" ] || [ -f "$SD/RESET_BT_HISTORY.txt" ]; then
        : > $MYDIR/reset_bt_history &&
            log "   Bluetooth device list will be cleared at the next MMI start (re-pair the phone)"
        # one-shot on the card too: a second run of this card must not reset again
        rm -f "$SD/RESET_BT_HISTORY" "$SD/RESET_BT_HISTORY.txt" &&
            log "   RESET_BT_HISTORY removed from the card (one-shot)"
    fi
    [ $ERR -eq 0 ] && : > $PERSIST/OpenHNav/bt_media_on && log "   flag set: $FLAG"
    finish

# =============================================================================
else    # uninstall
# =============================================================================
    log ""; log ">> uninstall"
    rm -f $PERSIST/OpenHNav/bt_media_on && log "   flag removed (gate 2 is now inactive)"
    # The firmware corrupts its own A2DP history records in bss.ddb, and those
    # would keep the HMI in its history-remove loop even on the factory
    # configuration. So instead of just deleting our hook, install a one-shot
    # cleanup hook: at the next start it moves bss.ddb/bss.bak aside, deletes
    # itself and starts the factory configuration.
    if [ ! -f $HOOK ] || [ "$(sum $HOOK)" = "$HOOK_SUM" ] || [ "$(sum $HOOK)" = "$CLEAN_SUM" ] || ours_old $HOOK; then
        if put "$CARD/payload/cleanupUsrPssBss.sh" $HOOK 755 "$CLEAN_SUM"; then
            log "   one-shot cleanup installed: at the next MMI start the Bluetooth device"
            log "   list is moved aside, then the factory Bluetooth start is used for good."
            log "   Pair the phone again after that restart."
        else
            rm -f $HOOK
            bad "could not install the cleanup hook; removed $HOOK (factory start; device list NOT cleaned)"
        fi
    else
        bad "$HOOK is not ours; left alone"
    fi
    if [ "$(nmark $LSD)" != "0" ]; then
        TMP=$MYDIR/lsd.sh.work; rm -f $TMP; cp $LSD $TMP
        grep -v "$MARK" $LSD > $TMP
        old=$(nlines $LSD); new=$(nlines $TMP)
        if [ "$new" != "$((old - 1))" ] || [ "$(nmark $TMP)" != "0" ] || [ "$(grep -c '^j9 ' $TMP)" != "1" ] || ! /bin/ksh -n $TMP 2>>"$LOG"; then
            bad "cleaned lsd.sh failed its check; lsd.sh not changed (flag is off, so the line is inactive)"
        elif efs_rw && put $TMP $LSD - "$(sum $TMP)"; then
            log "   OpenHNav line removed from lsd.sh (lines $old -> $new)"
        else
            bad "writing lsd.sh failed (flag is off, so the line is inactive)"
        fi
        efs_ro; rm -f $TMP
    else
        log "   lsd.sh has no OpenHNav line"
    fi
    rm -f $MYDIR/pss.cfg $MYDIR/pss_v1.cfg $MYDIR/pss_v2.cfg $MYDIR/pss_v3.cfg $MYDIR/pss_v4.cfg $MYDIR/pss_v5.cfg $MYDIR/pssbss.log $MYDIR/pssbss.log.old $MYDIR/fails
    log "   kept for reference: $MYDIR/lsd.sh.orig"
    finish
fi
