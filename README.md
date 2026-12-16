# teams-bookmarks

Microsoft Teams のチャネルを、PowerToys コマンドパレットから一瞬で開けるようにするツールです。
CSV にチャネルを書いて登録すれば、コマンドパレットで名前を打つだけでデスクトップアプリの Teams がそのチャネルを開きます。
時間割を用意すれば、`tm now`（今の授業）/ `tm next`（次の授業）でも開けます。

## まず開くファイル（入口はこの2つ）

| ファイル | 用途 |
|---|---|
| `BookmarkManagerGui.bat` | GUI を開く（今／次の授業、ブックマーク一覧、時間割編集、セットアップ） |
| `Register-Bookmarks.bat` | `bookmarks.csv` の内容をコマンドパレットに一括登録する |
| `Register-NowNext.bat` | `tm now` / `tm next` をコマンドパレットに登録する（初回と、フォルダを移したとき） |

普段は上の2つだけ覚えれば十分です。他の `.ps1` は GUI や bat から呼ばれる部品、または補助用です。

## ファイル一覧

| ファイル | 役割 |
|---|---|
| `BookmarkManagerGui.bat` | GUI の入口 |
| `scripts/BookmarkManagerGui.ps1` | GUI 本体 |
| `Register-Bookmarks.bat` | ブックマーク登録の入口（確認 → 登録） |
| `scripts/Import-TeamsBookmarks.ps1` | CSV → コマンドパレットの `bookmarks.json` へ登録する本体 |
| `scripts/Open-ClassChannel.ps1` | 時間割を見て今／次のコマのチャネルを開く本体 |
| `scripts/Register-NowNext.ps1` | コマンドパレットに `tm now` / `tm next` を登録する（初回のみ） |
| `scripts/Setup-Timetable.ps1` | 対話形式で時間割を作る補助（GUI のセットアップタブでも可） |
| `samples/bookmarks-sample.csv` | ブックマーク CSV の見本 |
| `samples/timetable-sample.csv` | 時間割 CSV の見本 |
| `samples/exceptions-sample.csv` | 例外日 CSV の見本 |

個人用の `bookmarks.csv` / `timetable.csv` / `exceptions.csv` は `.gitignore` で除外しています（リポジトリには含まれません）。

## 準備（初回だけ）

1. PowerToys のコマンドパレットで、一度だけ手でブックマークを1つ作ってください。
   ブックマーク保存ファイル（`bookmarks.json`）が作られ、スクリプトが自動で見つけられるようになります。
2. `samples/bookmarks-sample.csv` を真似て `bookmarks.csv` を作ります（下記）。
3. `Register-Bookmarks.bat` をダブルクリックして登録します。
4. `tm now` / `tm next` を使う場合は、時間割を用意してから次を実行します。

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\Register-NowNext.ps1
```

登録後はコマンドパレットを再起動すると反映されます（タスクトレイの PowerToys アイコンから終了 → 再起動）。

## bookmarks.csv の作り方

1行に1チャネル書きます。文字コードは UTF-8（Excel なら「CSV UTF-8」形式）。

```csv
name,url
tm suua,https://teams.microsoft.com/l/channel/...
tm eib,https://teams.microsoft.com/l/channel/...
```

- URL は Teams でチャネルを右クリック →「リンクを取得」でコピーしたもの。
- 名前はコマンドパレットで打つ言葉です。短く覚えやすい名前がおすすめです。
- Teams のリンクは `msteams://` に変換され、デスクトップアプリで直接開きます。
  ブラウザで開きたい場合は `scripts/Import-TeamsBookmarks.ps1 -KeepHttps` を使ってください。
- 既存のブックマークは消えません。URL が重複する行はスキップされます。
- 書き込む前に `bookmarks.json.bak-日時` というバックアップを作ります。
  戻したいときは GUI の「バックアップから戻す」か、そのファイルを `bookmarks.json` に上書きコピーしてください。

## 時間割（tm now / tm next 用）

`timetable.csv` をフォルダに置くだけで使えます。GUI のセットアップタブ、または `scripts/Setup-Timetable.ps1` でも作れます。

```csv
period,start,end,Mon,Tue,Wed,Thu,Fri
1,08:50,10:20,tm deji,tm suub,,tm eia,tm jou
2,10:30,12:00,tm suua,tm koku,tm butu,,tm kiso
```

- 1行が1コマ。`start` / `end` はコマの開始・終了時刻（学校に合わせて変更してください）
- 曜日の列にはブックマーク名を書きます。空きコマ・未登録のコマは空欄
- `tm now` は授業中ならそのコマ、休み時間・放課後・休日なら次のコマを開きます
- `tm next` は次に始まるコマを開きます。今日の授業が終わっていれば翌登校日の1コマ目が対象です

## 例外日（休業日・短縮授業）

`exceptions.csv` を置くと、時間割どおりでない日を反映できます。無ければ通常どおり動きます。

```csv
date,period,start,end,bookmark,note
2026-12-18,,,,,臨時休業
2026-12-17,3,10:30,11:10,,短縮授業（3コマ目の時刻だけ変更）
2026-12-17,4,,,none,4コマ目は授業なし
```

- `period` が空欄の行は「その日は授業なし」（休業日・祝日・長期休暇）
- `period` がある行はそのコマだけ上書き。空欄の項目は時間割のままで、`bookmark` に `none` と書くとそのコマは授業なし
- 見本は `samples/exceptions-sample.csv`

## GUI

`BookmarkManagerGui.bat` をダブルクリックすると開きます。

- 上部: 今／次の授業の表示と、そのまま開くボタン（30秒ごとに自動更新）
- ブックマークタブ: `bookmarks.csv` の一覧、選択して開く（ダブルクリックでも可）、CSV から再登録、バックアップから戻す
- 時間割タブ: `timetable.csv` を表で編集して保存（ブックマーク名の打ち間違いは保存時に警告）
- セットアップタブ: コマ数を選んで時間割を最初から作る

## 毎年の更新

新しい年度の `bookmarks.csv` を作って `Register-Bookmarks.bat` を回すだけです。
古い年度のブックマークは、コマンドパレットの設定 → 拡張機能 → ブックマークから削除してください。

## 動作環境

- Windows + PowerToys（コマンドパレット）
- Microsoft Teams デスクトップアプリ
- PowerShell 5.1 以降（Windows 標準のもので可、追加インストール不要）

## ライセンス

MIT License（`LICENSE` 参照）
