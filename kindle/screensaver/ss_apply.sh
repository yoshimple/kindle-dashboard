#!/bin/sh
# Name: Screensaver Apply
# Author: kindle-break
# /mnt/us/screensaver/bg_ss*.png をスリープ画面に適用し、広告スリープ画面を無効化する。
# 初回実行時のみ、元のスリープ画面を /mnt/us/screensaver_backup/ に退避する。
# 処理内容は ScreenSaverManager (madebyKir / MRZ-OW ScreenSaverZ) の
# screensaver-update.sh と ss_fix_install.sh を元にしている。

SRC=/mnt/us/screensaver
SYS=/usr/share/blanket/screensaver
BAK=/mnt/us/screensaver_backup
CONF=/etc/upstart/ss_fix.conf
LOG=$SRC/log.txt
ROW=5

msg() {
    echo "$(date '+%F %T') apply: $*" >> "$LOG"
    eips 1 "$ROW" "$*"
    ROW=$((ROW + 2))
}

fail() {
    msg "ERROR: $*"
    mntroot ro >/dev/null 2>&1
    exit 1
}

mkdir -p "$SRC"
msg "Screensaver Apply start"

ls "$SRC"/bg_ss*.png >/dev/null 2>&1 || fail "no bg_ss*.png in $SRC"

if [ ! -d "$BAK" ]; then
    mkdir -p "$BAK" || fail "mkdir $BAK"
    cp -p "$SYS"/* "$BAK"/ || fail "backup copy"
    msg "backup: $(ls "$BAK" | wc -l) files -> $BAK"
fi
[ "$(ls "$BAK" | wc -l)" -gt 0 ] || fail "backup is empty"

mntroot rw || fail "mntroot rw"
rm -f "$SYS"/bg_ss*.png
cp "$SRC"/bg_ss*.png "$SYS"/ || fail "copy images"
chmod 644 "$SYS"/bg_ss*.png

cat > "$CONF" <<'EOF' || fail "write $CONF"
description "Screensaver ad fix"

start on framework_ready and started pillow

script
    sleep 10
    . /etc/upstart/functions
    . /etc/upstart/blanket_functions
    f_blanket_unload_module ad_screensaver
    f_blanket_unload_module ad_screensaver_active
    f_blanket_load_module screensaver
end script
EOF
chmod 644 "$CONF"
mntroot ro

msg "copied $(ls "$SYS"/bg_ss*.png | wc -l) images, ad fix installed"
msg "Done. Please reboot."
