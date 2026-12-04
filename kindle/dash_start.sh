#!/bin/sh
# Name: Dashboard Start
# Author: kindle-break
# 天気ダッシュボードを開始する。USBケーブルを挿すと終了して通常画面に戻る。
setsid /mnt/us/dashboard/dash.sh </dev/null >/dev/null 2>&1 &
