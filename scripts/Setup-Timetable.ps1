<#
.SYNOPSIS
  対話形式で timetable.csv を作ります（tm now / tm next 用）。

.DESCRIPTION
  コマ数と各コマの開始・終了時刻、曜日ごとのブックマーク名を順に聞いて、
  同じフォルダに timetable.csv を書き出します（GUIの時間割タブでもそのまま編集できます）。
  ブックマーク名は bookmarks.csv に登録した名前（例: tm suua）を入力してください。
  空きコマ・未登録のコマは、そのままEnterで空欄にできます。

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File .\Setup-Timetable.ps1
#>

$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$outPath = Join-Path $here 'timetable.csv'

if (Test-Path $outPath) {
    $ans = Read-Host "timetable.csv が既にあります。上書きしますか？ [y/N]"
    if ($ans -ne 'y') {
        Write-Host "中止しました。"
        exit 0
    }
}

# bookmarks.csv があれば、登録済みの名前を候補として表示する
$knownNames = @()
$csvPath = Join-Path $here 'bookmarks.csv'
if (Test-Path $csvPath) {
    $knownNames = @(Import-Csv $csvPath -Encoding UTF8 | ForEach-Object { $_.name })
    if ($knownNames.Count -gt 0) {
        Write-Host "登録済みブックマーク名: $($knownNames -join ', ')"
        Write-Host ""
    }
}

function Read-Time {
    param([string]$Prompt, [string]$Default)
    while ($true) {
        $input = Read-Host "$Prompt [$Default]"
        if (-not $input) { $input = $Default }
        if ($input -match '^\d{1,2}:\d{2}$') {
            return ([timespan]::Parse($input)).ToString('hh\:mm')
        }
        Write-Host "  HH:mm 形式で入力してください（例: 08:50）"
    }
}

# コマ数と時刻
$periodCountInput = Read-Host "1日のコマ数 [4]"
$periodCount = if ($periodCountInput) { [int]$periodCountInput } else { 4 }

$defaultTimes = @(
    @('08:50', '10:20'), @('10:30', '12:00'), @('13:00', '14:30'),
    @('14:40', '16:10'), @('16:20', '17:50'), @('18:00', '19:30')
)

$periods = @()
for ($i = 1; $i -le $periodCount; $i++) {
    $def = if ($i -le $defaultTimes.Count) { $defaultTimes[$i - 1] } else { @('09:00', '10:30') }
    $start = Read-Time "$i コマ目の開始時刻" $def[0]
    $end = Read-Time "$i コマ目の終了時刻" $def[1]
    $periods += [ordered]@{ period = $i; start = $start; end = $end }
}

# 曜日ごとのブックマーク名
$dayDefs = @(
    @('Mon', '月'), @('Tue', '火'), @('Wed', '水'), @('Thu', '木'), @('Fri', '金')
)
$days = [ordered]@{}
foreach ($d in $dayDefs) {
    Write-Host ""
    Write-Host "$($d[1])曜日のブックマーク名を入力してください（空きコマはEnter）"
    $subjects = @()
    for ($i = 1; $i -le $periodCount; $i++) {
        $name = Read-Host "  $i コマ目"
        if ($name -and $knownNames.Count -gt 0 -and $knownNames -notcontains $name) {
            Write-Host "  注意: '$name' は bookmarks.csv にありません（後で追加する場合はそのままでOK）"
        }
        $subjects += $(if ($name) { $name } else { $null })
    }
    $days[$d[0]] = $subjects
}

# timetable.csv 形式（period,start,end,Mon,Tue,Wed,Thu,Fri）で書き出す
function ConvertTo-CsvField {
    param([string]$Value)
    if ($Value -match '[",]') { return '"' + ($Value -replace '"', '""') + '"' }
    return $Value
}
$lines = @('period,start,end,Mon,Tue,Wed,Thu,Fri')
for ($i = 0; $i -lt $periodCount; $i++) {
    $cells = @("$($periods[$i].period)", $periods[$i].start, $periods[$i].end)
    foreach ($d in $dayDefs) {
        $name = $days[$d[0]][$i]
        $cells += $(if ($name) { ConvertTo-CsvField $name } else { '' })
    }
    $lines += ($cells -join ',')
}
# BOMなしUTF-8で書き出す
[System.IO.File]::WriteAllText($outPath, ($lines -join "`r`n") + "`r`n", (New-Object System.Text.UTF8Encoding($false)))

Write-Host ""
Write-Host "timetable.csv を作成しました: $outPath"
Write-Host "次に Register-NowNext.ps1 を実行すると、コマンドパレットに tm now / tm next が登録されます。"
