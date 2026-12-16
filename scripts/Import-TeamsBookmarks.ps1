<#
.SYNOPSIS
  CSV (name,url) から PowerToys コマンドパレットのブックマークを一括登録します。

.DESCRIPTION
  - bookmarks.json の場所を自動で探します（見つからない場合は -BookmarksPath で指定）。
  - 既存のブックマークは残し、URL が重複する行はスキップします。
  - 書き込む前に bookmarks.json のバックアップ（日時付き）を作ります。
  - Teams のリンク (https://teams.microsoft.com/...) は既定で msteams:// に変換し、
    デスクトップアプリで直接開く形にします。-KeepHttps で変換を止められます。
  - -DryRun を付けると、書き込まずに登録予定だけ表示します。

.EXAMPLE
  .\Import-TeamsBookmarks.ps1 -CsvPath .\bookmarks.csv -DryRun
  .\Import-TeamsBookmarks.ps1 -CsvPath .\bookmarks.csv
#>
param(
    [Parameter(Mandatory = $true)]
    [string]$CsvPath,

    [string]$BookmarksPath,

    [switch]$KeepHttps,

    [switch]$DryRun
)

$ErrorActionPreference = 'Stop'

function Find-BookmarksJson {
    $candidates = @(
        (Join-Path $env:LOCALAPPDATA 'Packages\Microsoft.CommandPalette_8wekyb3d8bbwe\LocalState\Microsoft.CmdPal\bookmarks.json'),
        (Join-Path $env:LOCALAPPDATA 'Packages\Microsoft.CommandPalette_8wekyb3d8bbwe\LocalState\bookmarks.json'),
        (Join-Path $env:LOCALAPPDATA 'Microsoft.CmdPal\bookmarks.json')
    )
    foreach ($c in $candidates) {
        if (Test-Path $c) { return $c }
    }
    # 念のため LocalState 以下を再帰検索
    $pkgRoot = Join-Path $env:LOCALAPPDATA 'Packages'
    if (Test-Path $pkgRoot) {
        $hit = Get-ChildItem -Path $pkgRoot -Recurse -Filter 'bookmarks.json' -ErrorAction SilentlyContinue |
            Where-Object { $_.FullName -match 'CommandPalette|CmdPal' } |
            Select-Object -First 1
        if ($hit) { return $hit.FullName }
    }
    return $null
}

if (-not (Test-Path $CsvPath)) {
    throw "CSV が見つかりません: $CsvPath"
}

if (-not $BookmarksPath) {
    $BookmarksPath = Find-BookmarksJson
}
if (-not $BookmarksPath) {
    throw @"
bookmarks.json が見つかりませんでした。
コマンドパレットで一度だけ手でブックマークを作ってから、もう一度実行してください。
（ファイルが作られたら、このスクリプトが自動で見つけます）
"@
}
Write-Host "bookmarks.json: $BookmarksPath"

# 既存データを読み込む
$raw = Get-Content -Path $BookmarksPath -Raw -Encoding UTF8
if ([string]::IsNullOrWhiteSpace($raw)) {
    $data = [pscustomobject]@{ Data = @() }
} else {
    $data = $raw | ConvertFrom-Json
}
if ($null -eq $data.Data) {
    $data | Add-Member -NotePropertyName Data -NotePropertyValue @()
}
$existing = @($data.Data)

# 既存エントリのキー表記（Id/id, Name/name, Bookmark/bookmark）を真似る
$keyId = 'Id'; $keyName = 'Name'; $keyBookmark = 'Bookmark'
if ($existing.Count -gt 0) {
    $props = $existing[0].PSObject.Properties.Name
    foreach ($p in $props) {
        if ($p -ieq 'id')       { $keyId = $p }
        if ($p -ieq 'name')     { $keyName = $p }
        if ($p -ieq 'bookmark') { $keyBookmark = $p }
    }
}

$existingUrls = @{}
foreach ($e in $existing) {
    $u = $e.$keyBookmark
    if ($u) { $existingUrls[$u] = $true }
}

# CSV を読む（name,url の2列。ヘッダー必須）
$rows = Import-Csv -Path $CsvPath -Encoding UTF8
$added = @()
$skipped = @()

foreach ($row in $rows) {
    $name = ($row.name).Trim()
    $url  = ($row.url).Trim()
    if (-not $name -or -not $url) { continue }

    if (-not $KeepHttps -and $url -like 'https://teams.microsoft.com/*') {
        $url = 'msteams://' + $url.Substring('https://'.Length)
    }

    if ($existingUrls.ContainsKey($url)) {
        $skipped += $name
        continue
    }

    $entry = [ordered]@{}
    $entry[$keyId] = [guid]::NewGuid().ToString()
    $entry[$keyName] = $name
    $entry[$keyBookmark] = $url
    $added += [pscustomobject]$entry
    $existingUrls[$url] = $true
}

Write-Host ""
Write-Host "追加予定: $($added.Count) 件"
foreach ($a in $added) { Write-Host "  + $($a.$keyName)" }
if ($skipped.Count -gt 0) {
    Write-Host "スキップ（登録済み）: $($skipped.Count) 件"
    foreach ($s in $skipped) { Write-Host "  = $s" }
}

if ($DryRun) {
    Write-Host ""
    Write-Host "DryRun のため書き込んでいません。"
    return
}
if ($added.Count -eq 0) {
    Write-Host ""
    Write-Host "追加するものが無いので、書き込みは行いません。"
    return
}

# バックアップしてから書き込む
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$backup = "$BookmarksPath.bak-$stamp"
Copy-Item -Path $BookmarksPath -Destination $backup
Write-Host ""
Write-Host "バックアップ: $backup"

$data.Data = @($existing + $added)
$json = $data | ConvertTo-Json -Depth 5
[System.IO.File]::WriteAllText($BookmarksPath, $json, [System.Text.UTF8Encoding]::new($false))

Write-Host "完了: $($added.Count) 件を追加しました。コマンドパレットを開き直して確認してください。"
