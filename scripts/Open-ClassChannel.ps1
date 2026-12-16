<#
.SYNOPSIS
  時間割を見て、今のコマ（-When now）または次のコマ（-When next）の
  Teamsチャネルを開きます。

.DESCRIPTION
  同じフォルダの timetable.csv（無ければ timetable.json）と
  bookmarks.csv（名前→URL）を使います。
  exceptions.csv があれば、休業日・短縮授業などの例外日を反映します
  （書き方は README の「例外日CSV」を参照）。
  - now : 今の時間帯のコマを開く。休み時間中は次のコマを開く。
  - next: 次に始まるコマを開く。今日の授業が終わっていれば翌登校日の1コマ目。
  ブックマーク名が null のコマ（英語ⅢB・保健体育など）は開けずに知らせます。

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File .\Open-ClassChannel.ps1 -When now
  powershell -ExecutionPolicy Bypass -File .\Open-ClassChannel.ps1 -When next -DryRun
#>
param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('now', 'next')]
    [string]$When,

    [switch]$DryRun,

    # テスト用: 現在時刻の代わりに使う日時（例 "2026-12-16 09:00"）
    [string]$At
)

$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)

# 時間割は timetable.csv を優先し、無ければ timetable.json を読む
$periods = @()
$days = @{}
$csvTimetable = Join-Path $here 'timetable.csv'
if (Test-Path $csvTimetable) {
    foreach ($row in (Import-Csv $csvTimetable -Encoding UTF8)) {
        $periods += [pscustomobject]@{ period = [int]$row.period; start = $row.start; end = $row.end }
        foreach ($dayKey in @('Mon', 'Tue', 'Wed', 'Thu', 'Fri')) {
            if (-not $days.ContainsKey($dayKey)) { $days[$dayKey] = @() }
            $name = $row.$dayKey
            $days[$dayKey] += $(if ($name) { $name.Trim() } else { $null })
        }
    }
} else {
    $timetable = Get-Content (Join-Path $here 'timetable.json') -Raw -Encoding UTF8 | ConvertFrom-Json
    $periods = @($timetable.periods)
    foreach ($dayKey in @('Mon', 'Tue', 'Wed', 'Thu', 'Fri')) {
        $days[$dayKey] = @($timetable.days.$dayKey)
    }
}
$bookmarks = @{}
Import-Csv (Join-Path $here 'bookmarks.csv') -Encoding UTF8 | ForEach-Object {
    $bookmarks[$_.name] = $_.url
}

# 例外日（任意）: exceptions.csv
#   date,period,start,end,bookmark,note
#   period が空欄の行 = その日は授業なし（休業日・祝日など）
#   period がある行 = そのコマだけ上書き。空欄の項目は時間割のまま、
#   bookmark が none ならそのコマは授業なし
$exceptionDays = @{}
$exceptionPeriods = @{}
$exceptionsCsv = Join-Path $here 'exceptions.csv'
if (Test-Path $exceptionsCsv) {
    foreach ($row in (Import-Csv $exceptionsCsv -Encoding UTF8)) {
        if (-not $row.date) { continue }
        $dateKey = [datetime]::Parse($row.date.Trim()).ToString('yyyy-MM-dd')
        if (-not $row.period -or -not $row.period.Trim()) {
            $exceptionDays[$dateKey] = $true
        } else {
            $exceptionPeriods["$dateKey/$($row.period.Trim())"] = $row
        }
    }
}

$now = if ($At) { [datetime]::Parse($At) } else { Get-Date }
$dayNames = @('Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat')

# 指定日から数えて、授業のある日とコマの一覧を順に返す
function Get-ClassSlots {
    param([datetime]$From, [int]$DaysAhead)
    $slots = @()
    for ($d = 0; $d -le $DaysAhead; $d++) {
        $date = $From.Date.AddDays($d)
        $dateKey = $date.ToString('yyyy-MM-dd')
        if ($exceptionDays.ContainsKey($dateKey)) { continue }
        $dayKey = $dayNames[[int]$date.DayOfWeek]
        $subjects = $days[$dayKey]
        if (-not $subjects) { continue }
        for ($i = 0; $i -lt $periods.Count; $i++) {
            $p = $periods[$i]
            $start = $p.start
            $end = $p.end
            $name = $subjects[$i]
            $ex = $exceptionPeriods["$dateKey/$($p.period)"]
            if ($ex) {
                if ($ex.start -and $ex.start.Trim()) { $start = $ex.start.Trim() }
                if ($ex.end -and $ex.end.Trim()) { $end = $ex.end.Trim() }
                if ($ex.bookmark -and $ex.bookmark.Trim()) {
                    $name = if ($ex.bookmark.Trim() -eq 'none') { $null } else { $ex.bookmark.Trim() }
                }
            }
            $slots += [pscustomobject]@{
                Date    = $date
                DayKey  = $dayKey
                Period  = $p.period
                Start   = $date.Add([timespan]::Parse($start))
                End     = $date.Add([timespan]::Parse($end))
                Name    = $name
            }
        }
    }
    return $slots
}

# 長期休暇明けまで届くよう、3週間先まで探す
$slots = Get-ClassSlots -From $now -DaysAhead 21

if ($When -eq 'now') {
    $target = $slots | Where-Object { $now -ge $_.Start -and $now -lt $_.End } | Select-Object -First 1
    if (-not $target) {
        # 休み時間・放課後・休日: 次のコマを開く
        $target = $slots | Where-Object { $_.Start -gt $now -and $_.Name } | Select-Object -First 1
        if ($target) {
            Write-Host "今は授業時間外なので、次のコマを開きます。"
        }
    }
} else {
    # 空きコマ・未登録コマは飛ばして、次に開けるコマを選ぶ
    $target = $slots | Where-Object { $_.Start -gt $now -and $_.Name } | Select-Object -First 1
}

if (-not $target) {
    Write-Host "開けるコマが見つかりませんでした。timetable.csv を確認してください。"
    exit 1
}

$label = "{0} {1}コマ目 ({2}-{3})" -f $target.Date.ToString('M/d'), $target.Period,
    $target.Start.ToString('HH:mm'), $target.End.ToString('HH:mm')

if (-not $target.Name) {
    Write-Host "$label はブックマーク未登録のコマです（英語ⅢB・保健体育など）。"
    exit 1
}

$url = $bookmarks[$target.Name]
if (-not $url) {
    Write-Host "$label のブックマーク '$($target.Name)' が bookmarks.csv にありません。"
    exit 1
}

if ($url -like 'https://teams.microsoft.com/*') {
    $url = 'msteams://' + $url.Substring('https://'.Length)
}

Write-Host "$label : $($target.Name) を開きます。"
if ($DryRun) {
    Write-Host "[DryRun] $url"
} else {
    Start-Process $url
}
