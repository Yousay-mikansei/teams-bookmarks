<#
.SYNOPSIS
  コマンドパレットに「tm now」「tm next」を登録します。

.DESCRIPTION
  このスクリプトと同じフォルダにある Open-ClassChannel.ps1 を呼ぶ
  シェルコマンドとして、PowerToysコマンドパレットの bookmarks.json に
  2件追加します。既に同名があればスキップします。
  書き込み前にタイムスタンプ付きバックアップを作ります。

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File .\Register-NowNext.ps1 -DryRun
  powershell -ExecutionPolicy Bypass -File .\Register-NowNext.ps1
#>
param(
    [switch]$DryRun,
    # 既に同名が登録されている場合に、コマンドを差し替える
    [switch]$Force,
    [string]$BookmarksPath
)

$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$opener = Join-Path $here 'scripts\Open-ClassChannel.ps1'

if (-not (Test-Path $opener)) {
    throw "Open-ClassChannel.ps1 が見つかりません: $opener"
}

if (-not $BookmarksPath) {
    $candidates = @(
        (Join-Path $env:LOCALAPPDATA 'Packages\Microsoft.CommandPalette_8wekyb3d8bbwe\LocalState\bookmarks.json'),
        (Join-Path $env:LOCALAPPDATA 'Microsoft\PowerToys\CommandPalette\bookmarks.json')
    )
    $BookmarksPath = $candidates | Where-Object { Test-Path $_ } | Select-Object -First 1
    if (-not $BookmarksPath) {
        $found = Get-ChildItem (Join-Path $env:LOCALAPPDATA 'Packages') -Recurse -Filter 'bookmarks.json' -ErrorAction SilentlyContinue |
            Where-Object { $_.FullName -like '*CommandPalette*' } | Select-Object -First 1
        if ($found) { $BookmarksPath = $found.FullName }
    }
}
if (-not $BookmarksPath -or -not (Test-Path $BookmarksPath)) {
    throw "bookmarks.json が見つかりません。-BookmarksPath で場所を指定してください。"
}

Write-Host "bookmarks.json: $BookmarksPath"

$data = Get-Content $BookmarksPath -Raw -Encoding UTF8 | ConvertFrom-Json
$list = @($data.Data)

# 既存エントリのキー表記（Id/id など）に合わせる
$sample = $list | Select-Object -First 1
$idKey = if ($sample -and $sample.PSObject.Properties['id']) { 'id' } else { 'Id' }
$nameKey = if ($sample -and $sample.PSObject.Properties['name']) { 'name' } else { 'Name' }
$bookmarkKey = if ($sample -and $sample.PSObject.Properties['bookmark']) { 'bookmark' } else { 'Bookmark' }

$entries = @(
    @{ Name = 'tm now';  Command = "powershell -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$opener`" -When now" },
    @{ Name = 'tm next'; Command = "powershell -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$opener`" -When next" }
)

$added = 0
foreach ($e in $entries) {
    $existing = $list | Where-Object { $_.$nameKey -eq $e.Name } | Select-Object -First 1
    if ($existing) {
        if (-not $Force) {
            Write-Host "スキップ（登録済み）: $($e.Name)"
            continue
        }
        Write-Host "差し替え: $($e.Name) -> $($e.Command)"
        $existing.$bookmarkKey = $e.Command
        $added++
        continue
    }
    Write-Host "追加予定: $($e.Name) -> $($e.Command)"
    $obj = [ordered]@{}
    $obj[$idKey] = [guid]::NewGuid().ToString()
    $obj[$nameKey] = $e.Name
    $obj[$bookmarkKey] = $e.Command
    $list += [pscustomobject]$obj
    $added++
}

if ($added -eq 0) {
    Write-Host "追加するものはありませんでした。"
    exit 0
}
if ($DryRun) {
    Write-Host "[DryRun] 書き込みはしていません。"
    exit 0
}

$backup = "$BookmarksPath.bak-$(Get-Date -Format 'yyyyMMdd-HHmmss')"
Copy-Item $BookmarksPath $backup
Write-Host "バックアップ: $backup"

$data.Data = $list
$data | ConvertTo-Json -Depth 5 | Set-Content $BookmarksPath -Encoding UTF8
Write-Host "$added 件を登録しました。コマンドパレットで tm now / tm next と打ってみてください。"
