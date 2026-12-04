#!/bin/sh
# Name: Dashboard Start
# Author: kindle-break
# 天気ダッシュボードを開始する。待機中に電源ボタンを押すか、USBケーブルを挿すと終了して通常画面に戻る。
setsid /mnt/us/dashboard/dash.sh manual </dev/null >/dev/null 2>&1 &
