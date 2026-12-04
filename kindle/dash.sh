#!/bin/sh
# Kindle 天気ダッシュボード本体。
# - 1分ごとに左上へ時計を描き、それ以外の時間は省電力の待機（suspend to RAM）で寝る
# - FETCH_MINUTES の分にWi-Fiで画像を取得して全面を描き直す
# - NIGHT_START〜NIGHT_END 時台は停止して「夜間停止中」を表示する
# - USBケーブルを挿す（充電が始まる）と終了し、通常のKindle画面に戻る
# 参考: pascalw/kindle-dash

DIR=/mnt/us/dashboard
URL=https://yoshimple.github.io/kindle-dashboard/dashboard.png
IMG=$DIR/dashboard.png
LOG=$DIR/dash.log
FBINK=/mnt/us/libkh/bin/fbink
CLOCK_FONT=/usr/java/lib/fonts/Amazon-Ember-Bold.ttf
JP_FONT=/usr/java/lib/fonts/TBGothicBold_213.ttf
RTC=/dev/rtc1
FETCH_MINUTES="10 40"   # 毎時この分に画像を取りに行く（Actionsは :00/:30 実行だが遅れることがある）
NIGHT_START=1           # 1:00 から
NIGHT_END=7             # 7:00 まで停止

log() {
    [ -f "$LOG" ] && [ "$(wc -c < "$LOG")" -gt 200000 ] && mv "$LOG" "$LOG.old"
    echo "$(date '+%F %T') $*" >> "$LOG"
}

charging() { [ "$(lipc-get-prop com.lab126.powerd isCharging 2>/dev/null)" = "1" ]; }

wifi_up() {
    lipc-set-prop com.lab126.cmd wirelessEnable 1
    i=0
    while [ $i -lt 30 ]; do
        [ "$(lipc-get-prop com.lab126.wifid cmState 2>/dev/null)" = "CONNECTED" ] && return 0
        sleep 1
        i=$((i + 1))
    done
    return 1
}

fetch() {
    if ! wifi_up; then
        log "wifi: not connected"
        return 1
    fi
    if curl -fsS --max-time 30 -o "$IMG.new" "$URL"; then
        mv "$IMG.new" "$IMG"
        log "fetch ok, battery $(lipc-get-prop com.lab126.powerd battLevel)%"
        return 0
    fi
    log "fetch failed"
    rm -f "$IMG.new"
    return 1
}

draw_image() {
    [ -f "$IMG" ] && $FBINK -q -c -f -g file="$IMG"
}

# 時計の枠（left=20..330, top=8..104）を1回の書き換えで描く。文字が枠に収まらないと何も描かれないので px=96 まで。
# padding=BOTH で枠内の背景も同時に塗るので、消してから描く2段階のちらつきが出ない。
# 15分ごとに点滅する全面書き換え（-f）で、部分書き換えの残像を消す。
CLOCK_BOX="top=8,bottom=696,left=26,right=270,padding=BOTH"
draw_clock() {
    flash=""
    [ $(( $(date +%M | sed 's/^0//') % 15 )) -eq 0 ] && flash="-f"
    $FBINK -q $flash -M -t regular="$CLOCK_FONT",px=96,$CLOCK_BOX "$(date +%H:%M)"
}

draw_night() {
    $FBINK -q -f -m -M -t regular="$JP_FONT",px=30,$CLOCK_BOX "夜間停止中・${NIGHT_END}時に再開"
}

# 指定秒数だけ省電力の待機に入り、RTCで起きる。
# USB接続中（充電中）に待機すると再起動するため、そのときは普通に sleep する。
sleep_for() {
    s=$1
    [ "$s" -lt 5 ] && s=5
    if charging; then
        sleep "$s"
    else
        sleep 1   # 画面の書き換えが終わるのを待ってから待機に入る
        rtcwake -d "$RTC" -m mem -s "$((s - 1))" >/dev/null 2>&1 || sleep "$s"
    fi
}

secs_to_next_minute() { echo $((60 - $(date +%S | sed 's/^0//'))); }

secs_to_night_end() {
    h=$(date +%H | sed 's/^0//'); m=$(date +%M | sed 's/^0//'); s=$(date +%S | sed 's/^0//')
    echo $(((NIGHT_END - h) * 3600 - m * 60 - s))
}

cleanup() {
    log "stop"
    lipc-set-prop com.lab126.powerd preventScreenSaver 0
    start lab126_gui >/dev/null 2>&1
    exit 0
}

trap cleanup INT TERM

log "start"
was_charging=0
charging && was_charging=1
stop lab126_gui >/dev/null 2>&1
sleep 3
lipc-set-prop com.lab126.powerd preventScreenSaver 1
fetch
draw_image
need_fetch=0

while true; do
    # 充電していない状態からケーブルが挿されたら終了
    if charging; then
        [ "$was_charging" = "0" ] && cleanup
    else
        was_charging=0
    fi

    h=$(date +%H | sed 's/^0//')
    m=$(date +%M)
    if [ "$h" -ge "$NIGHT_START" ] && [ "$h" -lt "$NIGHT_END" ]; then
        log "night until ${NIGHT_END}:00"
        draw_night
        sleep_for "$(secs_to_night_end)"
        need_fetch=1
        continue
    fi

    for fm in $FETCH_MINUTES; do
        [ "$m" = "$fm" ] && need_fetch=1
    done
    if [ "$need_fetch" = "1" ]; then
        fetch && draw_image
        need_fetch=0
    fi
    draw_clock
    sleep_for "$(secs_to_next_minute)"
done
