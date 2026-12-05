# おまけ. スリープ画面を変える

スリープ画面を自作の画像に差し替え、広告つきモデルのスリープ中の広告を止めます。ダッシュボードとは別の機能なので、やらなくてもかまいません。

KUAL 用の ScreenSaverZ / ScreenSaverManager と同じ処理を、KUAL なしで動くスクリプトレットにしたものです（`kindle/screensaver/`）。

| スクリプトレット | ライブラリでの表示名 | 内容 |
|---|---|---|
| `ss_apply.sh` | Screensaver Apply | 画像を差し替え、広告を止める。初回だけ元の画像をバックアップする |
| `ss_restore.sh` | Screensaver Restore | バックアップから元の画像に戻し、広告を止める設定を外す |

## 画像を用意する

- **600x800、8bit グレースケールの PNG**（10世代の場合）
- ファイル名は `bg_ss00.png`、`bg_ss01.png` … とします。複数あると順に表示されます

Pillow で変換する例です。

```sh
python3 -c "from PIL import Image, ImageOps; ImageOps.fit(Image.open('photo.jpg').convert('L'), (600, 800)).save('bg_ss00.png')"
```

## 入れ方

1. Kindle を USB ストレージとして Mac につなぎます。
2. 次のようにコピーします。
   - `kindle/screensaver/ss_apply.sh` と `ss_restore.sh` → Kindle の `documents/`
   - 用意した `bg_ss*.png` → Kindle の `screensaver/`（フォルダがなければ作ります）
3. macOS が作った `._*` ファイルを消します。`documents` に `._ss_apply.sh` が残ると、偽のスクリプトレットとしてライブラリに並びます。
   ```sh
   find /Volumes/Kindle/documents /Volumes/Kindle/screensaver -name '._*' -delete
   ```
4. Kindle を取り出し、ライブラリの **Screensaver Apply** をタップします。画面の上の方に英語のメッセージが順に出て、最後に `Done. Please reboot.` と出れば成功です。
5. Kindle を再起動し（設定 → 端末オプション → 再起動）、電源ボタンを短く押してスリープ画面を確かめます。

## しくみ

`ss_apply.sh` は次のことをします。ログは `screensaver/log.txt` に残ります。

1. 初回だけ、元のスリープ画面（`/usr/share/blanket/screensaver/` の中身）を `/mnt/us/screensaver_backup/` にコピーする
2. `mntroot rw` でシステム領域を書き込めるようにし、元の `bg_ss*.png` を削除して、`/mnt/us/screensaver/bg_ss*.png` をコピーする
3. 広告のスリープ画面を止める upstart の設定 `/etc/upstart/ss_fix.conf` を置く
4. `mntroot ro` で読み取り専用に戻す

元に戻すときは **Screensaver Restore** をタップして再起動します。`screensaver_backup` フォルダは消さないでください。
