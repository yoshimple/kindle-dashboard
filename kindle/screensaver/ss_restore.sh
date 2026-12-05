#!/bin/sh
# Name: Screensaver Restore
# Author: kindle-break
# /mnt/us/screensaver_backup/ から元のスリープ画面を戻し、広告無効化の設定を外す。

SYS=/usr/share/blanket/screensaver
BAK=/mnt/us/screensaver_backup
CONF=/etc/upstart/ss_fix.conf
LOG=/mnt/us/screensaver/log.txt
ROW=5

msg() {
    echo "$(date '+%F %T') restore: $*" >> "$LOG"
    eips 1 "$ROW" "$*"
    ROW=$((ROW + 2))
}

fail() {
    msg "ERROR: $*"
    mntroot ro >/dev/null 2>&1
    exit 1
}

mkdir -p /mnt/us/screensaver
msg "Screensaver Restore start"
[ "$(ls "$BAK" 2>/dev/null | wc -l)" -gt 0 ] || fail "no backup in $BAK"

mntroot rw || fail "mntroot rw"
rm -f "$SYS"/bg_ss*.png
cp -p "$BAK"/* "$SYS"/ || fail "restore copy"
rm -f "$CONF"
mntroot ro

msg "restored $(ls "$BAK" | wc -l) files, ad fix removed"
msg "Done. Please reboot."
