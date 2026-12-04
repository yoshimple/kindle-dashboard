#!/bin/sh
# Name: Dashboard Start
# Author: kindle-break
# 天気ダッシュボードを開始する。電源ボタンを押すか、USBケーブルを挿すと終了して通常画面に戻る。
# 終了後にKindleの画面が立ち上がり直すとき、最後に開いたこのスクリプトが自動でもう一度実行されることがある。
# それでダッシュボードに戻ってしまわないよう、終了から3分以内は始めない。
last=$(cat /mnt/us/dashboard/last_stop 2>/dev/null)
[ $(( $(date +%s) - ${last:-0} )) -lt 180 ] && exit 0
setsid /mnt/us/dashboard/dash.sh </dev/null >/dev/null 2>&1 &
