#!/bin/sh
# Kindle 天気ダッシュボード本体。
# - 1分ごとに左上へ時計を描き、それ以外の時間は省電力の待機（suspend to RAM）で寝る
# - FETCH_MINUTES の分にWi-Fiで画像を取得して全面を描き直す
# - NIGHT_START〜NIGHT_END 時台は停止して「夜間停止中」を表示する
# - USBケーブルを挿す（充電が始まる）か、待機中に電源ボタンを押すと終了し、通常のKindle画面に戻る
# - 右上の「天気更新」の左に電池残量を出し、20%未満は黒の太字で警告
# - 天気を取りに行くたびに ntpdate で時刻を合わせ、取り終えたらWi-Fiを切る（電池の節約）
# - 起動時は保存済みの画像と時計を先に描き、天気の取得はそのあとにする（すぐ表示するため）
# - 実行中はフロントライトを消す（待機のたびに点滅するため）。終了時に元の明るさ・Wi-Fi設定へ戻す
# - 電池が EMPTY_BATTERY% 以下になったら終了する（止まった時計を残さないため）
# 参考: pascalw/kindle-dash

DIR=/mnt/us/dashboard
URL=https://yoshimple.github.io/kindle-dashboard/dashboard.png
IMG=$DIR/dashboard.png
LOG=$DIR/dash.log
FBINK=/mnt/us/libkh/bin/fbink
CLOCK_FONT=/usr/java/lib/fonts/Amazon-Ember-Bold.ttf
JP_FONT=/usr/java/lib/fonts/TBGothicBold_213.ttf
JP_MED_FONT=/usr/java/lib/fonts/TBGothicMed_213.ttf
RTC=/dev/rtc1
FETCH_MINUTES="15 45"   # 毎時この分に画像を取りに行く（Actionsは :05/:35 実行だが遅れることがある）
NIGHT_START=1           # 1:00 から
NIGHT_END=7             # 7:00 まで停止
LOW_BATTERY=20
EMPTY_BATTERY=5
LAST_STATUS=""

log() {
    [ -f "$LOG" ] && [ "$(wc -c < "$LOG")" -gt 200000 ] && mv "$LOG" "$LOG.old"
    echo "$(date '+%F %T') $*" >> "$LOG"
}

# USBがつながっているか。満充電だと isCharging が 0 になることがあるので、電源の接続状態も見る。
AC_ONLINE=/sys/class/power_supply/bd71827_ac/online
charging() { [ "$(cat $AC_ONLINE 2>/dev/null)" = "1" ] || [ "$(lipc-get-prop com.lab126.powerd isCharging 2>/dev/null)" = "1" ]; }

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

# 戻り値: 0=新しい画像を取得 / 2=前回と同じ画像 / 1=失敗
fetch() {
    if ! wifi_up; then
        log "wifi: not connected"
        wifi_off
        return 1
    fi
    curl -fsS --max-time 30 -o "$IMG.new" "$URL"
    ok=$?
    timeout 20 ntpdate pool.ntp.org >/dev/null 2>&1 || log "ntpdate failed"
    wifi_off
    # PNGでないもの（公衆Wi-Fiのログイン画面など）は捨て、保存済みの画像を残す
    if [ $ok -ne 0 ] || [ "$(dd if="$IMG.new" bs=1 skip=1 count=3 2>/dev/null)" != "PNG" ]; then
        log "fetch failed, battery $(battery)%"
        rm -f "$IMG.new"
        return 1
    fi
    if [ -f "$IMG" ] && [ "$(md5sum < "$IMG.new")" = "$(md5sum < "$IMG")" ]; then
        rm -f "$IMG.new"
        log "fetch same, battery $(battery)%"
        return 2
    fi
    if ! mv "$IMG.new" "$IMG"; then
        log "save failed"
        return 1
    fi
    log "fetch ok, battery $(battery)%"
    return 0
}

wifi_off() { lipc-set-prop com.lab126.cmd wirelessEnable 0; }

battery() { lipc-get-prop com.lab126.powerd battLevel 2>/dev/null; }

draw_image() {
    [ -f "$IMG" ] && $FBINK -q -c -f -g file="$IMG"
    LAST_STATUS=""   # 全面を描き直したので、ステータス行も描き直す
}

# 画像の「HH:MM 天気更新」（x=485..572）の左に電池残量を右端 x=475 でそろえて描く。内容が変わったときだけ描く。
# FBInkのTTFは右寄せできないので、実機で測った文字幅（数字1桁=8px）から左端を決める。
# 普段は灰色、LOW_BATTERY 未満は黒の太字で「要充電」を付ける。
draw_status() {
    b=$(battery)
    [ -n "$b" ] || return
    if [ "$b" -lt "$LOW_BATTERY" ]; then
        text="電池${b}%・要充電"; left=$((380 - 8 * ${#b})); opts="-t regular=$JP_FONT"
    else
        text="電池${b}%"; left=$((437 - 8 * ${#b})); opts="-C GRAY8 -t regular=$JP_MED_FONT"
    fi
    [ "$text" = "$LAST_STATUS" ] && return
    [ -n "$LAST_STATUS" ] && $FBINK -q -k top=71,left=350,width=134,height=21   # 前の文字（長いこともある）を消す
    $FBINK -q $opts,px=14,top=71,bottom=708,left=$left,right=116,padding=BOTH "$text"
    LAST_STATUS="$text"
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

# px=30 だと枠に収まらず2行に折り返すので px=26（実機で1行に収まることを確認）
draw_night() {
    $FBINK -q -f -m -M -t regular="$JP_FONT",px=26,$CLOCK_BOX "夜間停止中・${NIGHT_END}時に再開"
}

# 指定秒数だけ省電力の待機に入り、RTCで起きる。
# USB接続中（充電中）に待機すると再起動するため、そのときは普通に sleep する。
sleep_for() {
    s=$(($1 - 1))
    [ "$s" -lt 4 ] && s=4
    sleep 1   # 画面の書き換えが終わるのを待つ
    # USBが外れていると確認できたときだけ待機に入る（状態が取れないときも待機しない）
    if [ "$(cat $AC_ONLINE 2>/dev/null)" != "0" ] || [ "$(lipc-get-prop com.lab126.powerd isCharging 2>/dev/null)" != "0" ]; then
        sleep "$s"
        return
    fi
    t0=$(date +%s)
    if ! rtcwake -d "$RTC" -m mem -s "$s" >/dev/null 2>&1; then
        log "rtcwake failed"
        sleep "$s"
        return
    fi
    # 予定より5秒以上早く起きた = 電源ボタンで起こされた → 終了してホームへ戻る
    el=$(( $(date +%s) - t0 ))
    if [ "$el" -le $((s - 5)) ]; then
        log "woken early (power button) after ${el}s of ${s}s"
        cleanup
    fi
}

secs_to_next_minute() { echo $((60 - $(date +%S | sed 's/^0//'))); }

secs_to_night_end() {
    h=$(date +%H | sed 's/^0//'); m=$(date +%M | sed 's/^0//'); s=$(date +%S | sed 's/^0//')
    echo $(((NIGHT_END - h) * 3600 - m * 60 - s))
}

# 引数: 画面に出す文言（省略時は「ホームに戻っています…」）
cleanup() {
    trap '' INT TERM   # 終了処理の途中でもう一度呼ばれないようにする
    log "stop"
    $FBINK -q -c -f -m -M -t regular="$JP_FONT",px=30 "${1:-ホームに戻っています…}"
    sleep 1
    before=$(head -c 486400 /dev/fb0 | md5sum)
    lipc-set-prop com.lab126.powerd preventScreenSaver 0
    # 起動時にGUIを止めると、まれにホーム画面アプリが異常終了し、報告ファイルがライブラリに並ぶ。
    # 消さずにライブラリの外へ移す（不要なら $DIR/crash/ を手で消す）
    mkdir -p "$DIR/crash"
    mv /mnt/us/documents/KPPMainAppV2_*_crash_* "$DIR/crash/" 2>/dev/null
    [ -n "$FL_SAVED" ] && lipc-set-prop com.lab126.powerd flIntensity "$FL_SAVED"   # ライトを元の明るさに戻す
    lipc-set-prop com.lab126.cmd wirelessEnable "${WIFI_SAVED:-1}"   # 取得のたびに切っていたWi-Fiを起動前の設定に戻す
    start lab126_gui >/dev/null 2>&1
    exec 9>&-   # 二重起動防止のロックを外す（下の待ち時間中にもう一度始められるように）
    # 通常は1分ほどでKindleがホームを描く。まれに描かれないまま止まるので、
    # 2分半たっても画面が変わっていなければホームを開く（早く送ると「アプリケーションエラー」になる）。
    sleep 150
    [ "$(head -c 486400 /dev/fb0 | md5sum)" = "$before" ] && lipc-set-prop com.lab126.appmgrd start app://com.lab126.booklet.home
    exit 0
}

# 二重起動を防ぐ。ロックは終了処理を含めてプロセスが終わるまで持つ。
exec 9>/tmp/dashboard.lock || exit 1
flock -n 9 || exit 0
# 引数なしは /etc/upstart/dashboard.conf からの自動起動。この起動はKindleの画面が立ち上がるたび
# （ダッシュボード終了後も）に来るので、本体の起動後1回だけにする。手動で始めたときも印を付け、
# 終了後に自動起動で再開しないようにする。/tmp は再起動で消える。
[ "$1" != "manual" ] && [ -f /tmp/dashboard_autostarted ] && exit 0
touch /tmp/dashboard_autostarted

trap cleanup INT TERM

log "start (usb=$(cat $AC_ONLINE 2>/dev/null) charging=$(lipc-get-prop com.lab126.powerd isCharging 2>/dev/null) battery=$(battery)%)"
was_charging=0
charging && was_charging=1
stop lab126_gui >/dev/null 2>&1
usleep 1500000   # GUIの終了時の描画が終わるのを待つ（KOReaderは1.25秒）
lipc-set-prop com.lab126.powerd preventScreenSaver 1
FL_SAVED=$(lipc-get-prop com.lab126.powerd flIntensity 2>/dev/null)
WIFI_SAVED=$(lipc-get-prop com.lab126.cmd wirelessEnable 2>/dev/null)
lipc-set-prop com.lab126.powerd flIntensity 0
# 保存済みの画像と時計を先に描き、天気の取得はメインループに任せる（夜間なら取得せず夜間表示になる）
draw_image
h=$(date +%H | sed 's/^0//')
if [ "$h" -lt "$NIGHT_START" ] || [ "$h" -ge "$NIGHT_END" ]; then
    draw_clock
    draw_status
fi
need_fetch=1

while true; do
    # 充電していない状態からケーブルが挿されたら終了
    if charging; then
        [ "$was_charging" = "0" ] && cleanup
    else
        was_charging=0
    fi
    b=$(battery)
    if [ -n "$b" ] && [ "$b" -le "$EMPTY_BATTERY" ]; then
        log "battery ${b}%"
        cleanup "電池が少ないので終了します"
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
    draw_status
    sleep_for "$(secs_to_next_minute)"
done
