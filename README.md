# teams-bookmarks

Microsoft Teams のチャネルを、PowerToys コマンドパレットから一瞬で開けるようにするツールです。

Teams でチャネルを探すのは地味に面倒です。このツールを使うと、コマンドパレットで `tm suua` のように打つだけで、デスクトップアプリの Teams がそのチャネルを直接開きます。時間割を用意すれば、`tm now`（今の授業）/ `tm next`（次の授業）でも開けます。

## 動作環境

- Windows
- [PowerToys](https://learn.microsoft.com/ja-jp/windows/powertoys/)（コマンドパレットを使うため）
- Microsoft Teams デスクトップアプリ
- PowerShell 5.1 以降（Windows 標準のもので可。追加インストール不要）

## まず開くファイル（入口はこの3つ）

ダブルクリックで使うのは、この3つの bat ファイルだけです。

| ファイル | 用途 | 使う場面 |
|---|---|---|
| `Register-Bookmarks.bat` | `bookmarks.csv` の内容をコマンドパレットに一括登録する | 初回と、CSV を書き換えたとき |
| `Register-NowNext.bat` | `tm now` / `tm next` をコマンドパレットに登録する | 初回と、フォルダを移したとき |
| `BookmarkManagerGui.bat` | GUI を開く（今／次の授業、ブックマーク一覧、時間割編集、セットアップ） | 普段の確認・編集 |

他の `.ps1` ファイルは bat や GUI から呼ばれる部品なので、直接開く必要はありません。

## 初回セットアップ

1. **コマンドパレットでブックマークを1つ作る**
   PowerToys のコマンドパレットを開き、手でブックマークを1つ作ってください（中身は何でも可）。ブックマークの保存ファイル（`bookmarks.json`）が作られ、このツールが自動で見つけられるようになります。

2. **`bookmarks.csv` を作る**
   `samples/bookmarks-sample.csv` を真似て、このフォルダ（bat と同じ場所）に `bookmarks.csv` を作ります。作り方は下の「bookmarks.csv の作り方」を見てください。

3. **ブックマークを登録する**
   `Register-Bookmarks.bat` をダブルクリックします。登録予定が表示されるので、内容を確認して `y` を入力してください。

4. **コマンドパレットを再起動する**
   タスクトレイの PowerToys アイコンから終了 → 再起動すると、登録したブックマークが使えるようになります。

5. **（任意）`tm now` / `tm next` を使う場合**
   時間割ファイル `timetable.csv` を用意してから（下の「時間割」参照）、`Register-NowNext.bat` をダブルクリックし、コマンドパレットを再起動してください。

## bookmarks.csv の作り方

1行に1チャネル書きます。文字コードは UTF-8（Excel で作る場合は「CSV UTF-8」形式で保存）。

```csv
name,url
tm suua,https://teams.microsoft.com/l/channel/...
tm eib,https://teams.microsoft.com/l/channel/...
```

- **url**: Teams でチャネルを右クリック →「リンクを取得」でコピーしたもの。
- **name**: コマンドパレットで打つ言葉です。短く覚えやすい名前がおすすめです（例: 数学A → `tm suua`）。
- Teams のリンクは `msteams://` に変換され、デスクトップアプリで直接開きます。ブラウザで開きたい場合は `scripts/Import-TeamsBookmarks.ps1 -KeepHttps` を使ってください。
- 既存のブックマークは消えません。URL が重複する行はスキップされます。
- 書き込む前に `bookmarks.json.bak-日時` というバックアップを作ります。戻したいときは GUI の「バックアップから戻す」か、そのファイルを `bookmarks.json` に上書きコピーしてください。

## 時間割（tm now / tm next 用）

`timetable.csv` をこのフォルダに置くと、`tm now` / `tm next` が使えます。GUI のセットアップタブ、または `scripts/Setup-Timetable.ps1` でも作れます。見本は `samples/timetable-sample.csv` です。

```csv
period,start,end,Mon,Tue,Wed,Thu,Fri
1,08:50,10:20,tm deji,tm suub,,tm eia,tm jou
2,10:30,12:00,tm suua,tm koku,tm butu,,tm kiso
```

- 1行が1コマです。`start` / `end` はコマの開始・終了時刻なので、自分の学校・職場の時刻に合わせてください。
- 曜日の列には `bookmarks.csv` に登録した名前を書きます。空きコマ・未登録のコマは空欄にしてください。
- `tm now` は授業中ならそのコマ、休み時間・放課後・休日なら次のコマを開きます。
- `tm next` は次に始まるコマを開きます。今日の授業が終わっていれば、翌登校日の1コマ目が対象です。

## 例外日（休業日・短縮授業）

`exceptions.csv` を置くと、時間割どおりでない日を反映できます。無ければ通常どおり動きます。見本は `samples/exceptions-sample.csv` です。

```csv
date,period,start,end,bookmark,note
2026-12-18,,,,,臨時休業
2026-12-17,3,10:30,11:10,,短縮授業（3コマ目の時刻だけ変更）
2026-12-17,4,,,none,4コマ目は授業なし
```

- `period` が空欄の行は「その日は授業なし」（休業日・祝日・長期休暇）。
- `period` がある行はそのコマだけ上書きします。空欄の項目は時間割のままで、`bookmark` に `none` と書くとそのコマは授業なしになります。

## GUI

`BookmarkManagerGui.bat` をダブルクリックすると開きます。

- **上部**: 今／次の授業の表示と、そのまま開くボタン（30秒ごとに自動更新）
- **ブックマークタブ**: `bookmarks.csv` の一覧、選択して開く（ダブルクリックでも可）、CSV から再登録、バックアップから戻す
- **時間割タブ**: `timetable.csv` を表で編集して保存（ブックマーク名の打ち間違いは保存時に警告）
- **セットアップタブ**: コマ数を選んで時間割を最初から作る

## フォルダ構成

```
teams-bookmarks/
├─ Register-Bookmarks.bat    ← 入口: ブックマーク登録
├─ Register-NowNext.bat      ← 入口: tm now / tm next 登録
├─ BookmarkManagerGui.bat    ← 入口: GUI
├─ bookmarks.csv             ← 自分で作る（個人用、リポジトリには含まれない）
├─ timetable.csv             ← 自分で作る（個人用、任意）
├─ exceptions.csv            ← 自分で作る（個人用、任意）
├─ scripts/                  ← 本体のスクリプト（直接開く必要なし）
├─ samples/                  ← CSV の見本
├─ README.md
└─ LICENSE
```

個人用の `bookmarks.csv` / `timetable.csv` / `exceptions.csv` は `.gitignore` で除外しているので、リポジトリには含まれません。

## 毎年の更新

新しい年度の `bookmarks.csv` を作って `Register-Bookmarks.bat` を回すだけです。
古い年度のブックマークは、コマンドパレットの設定 → 拡張機能 → ブックマークから削除してください。

## よくある質問

**登録したのにコマンドパレットに出てこない**
コマンドパレットは起動時にブックマークを読み込むため、登録後は再起動が必要です。タスクトレイの PowerToys アイコンから終了 → 再起動してください。

**`tm now` / `tm next` でターミナルが一瞬出る**
仕様です。完全に隠す方法はセキュリティソフトのふるまい検知に引っかかることがあるため、安全側の方法を使っています。

**フォルダを移したら `tm now` / `tm next` が動かなくなった**
登録時にスクリプトの場所を記録しているためです。移した先で `Register-NowNext.bat` をもう一度実行してください。

**スクリプトの実行がブロックされる**
bat ファイル経由なら実行ポリシーを回避して起動します。`.ps1` を直接実行する場合は `powershell -ExecutionPolicy Bypass -File .\scripts\...` の形で実行してください。

## ライセンス

MIT License（`LICENSE` 参照）
