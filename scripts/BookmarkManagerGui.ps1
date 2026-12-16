<#
.SYNOPSIS
  TeamsブックマークツールのGUIです。

.DESCRIPTION
  ブックマーク一覧（bookmarks.csv）と時間割（timetable.csv）を画面で確認・編集し、
  今／次の授業を開いたり、コマンドパレットへ再登録したりできます。
  追加インストールは不要です（Windows標準のWindows Formsを使います）。

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File .\BookmarkManagerGui.ps1
#>

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()
[System.Windows.Forms.Application]::SetCompatibleTextRenderingDefault($false)
try {
    Add-Type -Name Dpi -Namespace Win32 -MemberDefinition '[System.Runtime.InteropServices.DllImport("user32.dll")] public static extern bool SetProcessDPIAware();'
    [Win32.Dpi]::SetProcessDPIAware() | Out-Null
} catch {}
$uiFont = New-Object System.Drawing.Font('Yu Gothic UI', 9)

$here = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$bookmarksCsv = Join-Path $here 'bookmarks.csv'
$timetableCsv = Join-Path $here 'timetable.csv'
$dayKeys = @('Mon', 'Tue', 'Wed', 'Thu', 'Fri')
$dayLabels = @('月', '火', '水', '木', '金')

function Read-Bookmarks {
    if (-not (Test-Path $bookmarksCsv)) { return @() }
    return @(Import-Csv $bookmarksCsv -Encoding UTF8)
}

function Read-Timetable {
    if (-not (Test-Path $timetableCsv)) { return @() }
    return @(Import-Csv $timetableCsv -Encoding UTF8)
}

function Get-ClassSlot {
    param([string]$When)
    $rows = Read-Timetable
    $now = Get-Date
    $slots = @()
    for ($d = 0; $d -le 7; $d++) {
        $date = $now.Date.AddDays($d)
        $dayKey = @('Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat')[[int]$date.DayOfWeek]
        if ($dayKeys -notcontains $dayKey) { continue }
        foreach ($row in $rows) {
            $slots += [pscustomobject]@{
                Date = $date; Period = [int]$row.period
                Start = $date.Add([timespan]::Parse($row.start))
                End = $date.Add([timespan]::Parse($row.end))
                Name = $row.$dayKey
            }
        }
    }
    if ($When -eq 'now') {
        $t = $slots | Where-Object { $now -ge $_.Start -and $now -lt $_.End } | Select-Object -First 1
        if (-not $t) { $t = $slots | Where-Object { $_.Start -gt $now -and $_.Name } | Select-Object -First 1 }
        return $t
    }
    return $slots | Where-Object { $_.Start -gt $now -and $_.Name } | Select-Object -First 1
}

function Open-Bookmark {
    param([string]$Name)
    $bm = Read-Bookmarks | Where-Object { $_.name -eq $Name } | Select-Object -First 1
    if (-not $bm) {
        [System.Windows.Forms.MessageBox]::Show("ブックマーク '$Name' が bookmarks.csv にありません。", 'Teamsブックマーク') | Out-Null
        return
    }
    $url = $bm.url
    if ($url -like 'https://teams.microsoft.com/*') {
        $url = 'msteams://' + $url.Substring('https://'.Length)
    }
    Start-Process $url
}

# ---- フォーム ----
$form = New-Object System.Windows.Forms.Form
$form.Text = 'Teamsブックマーク'
$form.Font = $uiFont
$form.Size = New-Object System.Drawing.Size(880, 620)
$form.StartPosition = 'CenterScreen'
$form.Font = New-Object System.Drawing.Font('Yu Gothic UI', 10)

# 上部: 今／次の授業
$topPanel = New-Object System.Windows.Forms.Panel
$topPanel.Dock = 'Top'
$topPanel.Height = 84
$form.Controls.Add($topPanel)

$nowLabel = New-Object System.Windows.Forms.Label
$nowLabel.Location = New-Object System.Drawing.Point(12, 10)
$nowLabel.Size = New-Object System.Drawing.Size(560, 28)
$topPanel.Controls.Add($nowLabel)

$nextLabel = New-Object System.Windows.Forms.Label
$nextLabel.Location = New-Object System.Drawing.Point(12, 44)
$nextLabel.Size = New-Object System.Drawing.Size(560, 28)
$topPanel.Controls.Add($nextLabel)

$nowButton = New-Object System.Windows.Forms.Button
$nowButton.Text = '今の授業を開く'
$nowButton.Location = New-Object System.Drawing.Point(600, 8)
$nowButton.Size = New-Object System.Drawing.Size(150, 30)
$topPanel.Controls.Add($nowButton)

$nextButton = New-Object System.Windows.Forms.Button
$nextButton.Text = '次の授業を開く'
$nextButton.Location = New-Object System.Drawing.Point(600, 42)
$nextButton.Size = New-Object System.Drawing.Size(150, 30)
$topPanel.Controls.Add($nextButton)

function Update-NowNext {
    $nowSlot = Get-ClassSlot 'now'
    $nextSlot = Get-ClassSlot 'next'
    $fmt = {
        param($label, $slot)
        if (-not $slot) { return "$label : なし" }
        $name = if ($slot.Name) { $slot.Name } else { '（未登録）' }
        return "$label : {0} {1}コマ目 {2}-{3}  {4}" -f $slot.Date.ToString('M/d'), $slot.Period,
            $slot.Start.ToString('HH:mm'), $slot.End.ToString('HH:mm'), $name
    }
    $nowLabel.Text = & $fmt '今' $nowSlot
    $nextLabel.Text = & $fmt '次' $nextSlot
    $script:nowSlot = $nowSlot
    $script:nextSlot = $nextSlot
}

$nowButton.Add_Click({
    if ($script:nowSlot -and $script:nowSlot.Name) { Open-Bookmark $script:nowSlot.Name }
})
$nextButton.Add_Click({
    if ($script:nextSlot -and $script:nextSlot.Name) { Open-Bookmark $script:nextSlot.Name }
})

$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = 30000
$timer.Add_Tick({ Update-NowNext })
$timer.Start()

# ---- タブ ----
$tabs = New-Object System.Windows.Forms.TabControl
$tabs.Dock = 'Fill'
$form.Controls.Add($tabs)
$tabs.BringToFront()

# ブックマークタブ
$bmTab = New-Object System.Windows.Forms.TabPage
$bmTab.Text = 'ブックマーク'
$tabs.TabPages.Add($bmTab)

$bmGrid = New-Object System.Windows.Forms.DataGridView
$bmGrid.Dock = 'Fill'
$bmGrid.AllowUserToAddRows = $false
$bmGrid.ReadOnly = $true
$bmGrid.SelectionMode = 'FullRowSelect'
$bmGrid.AutoSizeColumnsMode = 'Fill'
$bmTab.Controls.Add($bmGrid)

$bmButtons = New-Object System.Windows.Forms.Panel
$bmButtons.Dock = 'Bottom'
$bmButtons.Height = 44
$bmTab.Controls.Add($bmButtons)

function New-Button {
    param([string]$Text, [int]$X, [System.Windows.Forms.Control]$Parent)
    $b = New-Object System.Windows.Forms.Button
    $b.Text = $Text
    $b.Location = New-Object System.Drawing.Point($X, 7)
    $b.Size = New-Object System.Drawing.Size(170, 30)
    $Parent.Controls.Add($b)
    return $b
}

$openButton = New-Button '選択したものを開く' 8 $bmButtons
$importButton = New-Button 'CSVから再登録' 186 $bmButtons
$restoreButton = New-Button 'バックアップから戻す' 364 $bmButtons
$reloadButton = New-Button '再読み込み' 542 $bmButtons

function Load-BookmarksGrid {
    $bmGrid.Columns.Clear()
    $bmGrid.Columns.Add('name', '名前') | Out-Null
    $bmGrid.Columns.Add('url', 'URL') | Out-Null
    foreach ($bm in (Read-Bookmarks)) {
        $bmGrid.Rows.Add($bm.name, $bm.url) | Out-Null
    }
}

$openButton.Add_Click({
    if ($bmGrid.SelectedRows.Count -gt 0) {
        Open-Bookmark $bmGrid.SelectedRows[0].Cells[0].Value
    }
})
$bmGrid.Add_CellDoubleClick({
    if ($bmGrid.SelectedRows.Count -gt 0) {
        Open-Bookmark $bmGrid.SelectedRows[0].Cells[0].Value
    }
})
$importButton.Add_Click({
    $script = Join-Path $here 'scripts\Import-TeamsBookmarks.ps1'
    $out = & powershell -ExecutionPolicy Bypass -File $script -CsvPath $bookmarksCsv 2>&1 | Out-String
    [System.Windows.Forms.MessageBox]::Show($out, 'CSVから再登録') | Out-Null
})
$restoreButton.Add_Click({
    $candidates = @(
        (Join-Path $env:LOCALAPPDATA 'Packages\Microsoft.CommandPalette_8wekyb3d8bbwe\LocalState\bookmarks.json')
    )
    $jsonPath = $candidates | Where-Object { Test-Path $_ } | Select-Object -First 1
    if (-not $jsonPath) {
        [System.Windows.Forms.MessageBox]::Show('bookmarks.json が見つかりません。', 'バックアップから戻す') | Out-Null
        return
    }
    $backup = Get-ChildItem "$jsonPath.bak-*" -ErrorAction SilentlyContinue |
        Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if (-not $backup) {
        [System.Windows.Forms.MessageBox]::Show('バックアップがありません。', 'バックアップから戻す') | Out-Null
        return
    }
    $ans = [System.Windows.Forms.MessageBox]::Show(
        "最新のバックアップ（$($backup.Name)）に戻しますか？`nコマンドパレットの再起動が必要な場合があります。",
        'バックアップから戻す', 'YesNo')
    if ($ans -eq 'Yes') {
        Copy-Item $backup.FullName $jsonPath -Force
        [System.Windows.Forms.MessageBox]::Show('戻しました。', 'バックアップから戻す') | Out-Null
    }
})
$reloadButton.Add_Click({ Load-BookmarksGrid; Update-NowNext })

# 時間割タブ
$ttTab = New-Object System.Windows.Forms.TabPage
$ttTab.Text = '時間割'
$tabs.TabPages.Add($ttTab)

$ttGrid = New-Object System.Windows.Forms.DataGridView
$ttGrid.Dock = 'Fill'
$ttGrid.AllowUserToAddRows = $false
$ttGrid.AutoSizeColumnsMode = 'Fill'
$ttTab.Controls.Add($ttGrid)

$ttButtons = New-Object System.Windows.Forms.Panel
$ttButtons.Dock = 'Bottom'
$ttButtons.Height = 44
$ttTab.Controls.Add($ttButtons)

$saveButton = New-Button '時間割を保存' 8 $ttButtons
$ttReloadButton = New-Button '再読み込み' 186 $ttButtons

function Load-TimetableGrid {
    $ttGrid.Columns.Clear()
    $ttGrid.Columns.Add('period', 'コマ') | Out-Null
    $ttGrid.Columns.Add('start', '開始') | Out-Null
    $ttGrid.Columns.Add('end', '終了') | Out-Null
    for ($i = 0; $i -lt $dayKeys.Count; $i++) {
        $ttGrid.Columns.Add($dayKeys[$i], $dayLabels[$i]) | Out-Null
    }
    foreach ($row in (Read-Timetable)) {
        $ttGrid.Rows.Add($row.period, $row.start, $row.end,
            $row.Mon, $row.Tue, $row.Wed, $row.Thu, $row.Fri) | Out-Null
    }
}

$saveButton.Add_Click({
    $known = @(Read-Bookmarks | ForEach-Object { $_.name })
    $lines = @('period,start,end,Mon,Tue,Wed,Thu,Fri')
    $warnings = @()
    foreach ($row in $ttGrid.Rows) {
        if ($row.IsNewRow) { continue }
        $cells = @()
        for ($c = 0; $c -lt 8; $c++) {
            $v = $row.Cells[$c].Value
            $cells += $(if ($v) { ([string]$v).Trim() } else { '' })
        }
        for ($c = 3; $c -lt 8; $c++) {
            if ($cells[$c] -and $known -notcontains $cells[$c]) {
                $warnings += "'$($cells[$c])' は bookmarks.csv にありません"
            }
        }
        $lines += ($cells -join ',')
    }
    [System.IO.File]::WriteAllLines($timetableCsv, $lines, (New-Object System.Text.UTF8Encoding($false)))
    Update-NowNext
    $msg = 'timetable.csv に保存しました。'
    if ($warnings.Count -gt 0) { $msg += "`n`n注意:`n" + ($warnings -join "`n") }
    [System.Windows.Forms.MessageBox]::Show($msg, '時間割を保存') | Out-Null
})
$ttReloadButton.Add_Click({ Load-TimetableGrid })


# セットアップタブ（時間割を最初から作る）
$setupTab = New-Object System.Windows.Forms.TabPage
$setupTab.Text = 'セットアップ'
$tabs.TabPages.Add($setupTab)

$setupLabel = New-Object System.Windows.Forms.Label
$setupLabel.Text = '1日のコマ数:'
$setupLabel.Location = New-Object System.Drawing.Point(12, 14)
$setupLabel.Size = New-Object System.Drawing.Size(110, 24)
$setupTab.Controls.Add($setupLabel)

$periodCountBox = New-Object System.Windows.Forms.NumericUpDown
$periodCountBox.Minimum = 1
$periodCountBox.Maximum = 8
$periodCountBox.Value = 4
$periodCountBox.Location = New-Object System.Drawing.Point(126, 12)
$periodCountBox.Size = New-Object System.Drawing.Size(60, 24)
$setupTab.Controls.Add($periodCountBox)

$makeTableButton = New-Object System.Windows.Forms.Button
$makeTableButton.Text = '表を作る'
$makeTableButton.Location = New-Object System.Drawing.Point(198, 10)
$makeTableButton.Size = New-Object System.Drawing.Size(110, 28)
$setupTab.Controls.Add($makeTableButton)

$setupNote = New-Object System.Windows.Forms.Label
$setupNote.Text = '時刻とブックマーク名を入力して「時間割として保存」を押してください。空きコマは空欄のままです。'
$setupNote.Location = New-Object System.Drawing.Point(320, 14)
$setupNote.Size = New-Object System.Drawing.Size(460, 24)
$setupNote.Anchor = 'Top,Left,Right'
$setupTab.Controls.Add($setupNote)

$setupGrid = New-Object System.Windows.Forms.DataGridView
$setupGrid.Location = New-Object System.Drawing.Point(0, 48)
$setupGrid.Size = New-Object System.Drawing.Size(864, 330)
$setupGrid.Anchor = 'Top,Left,Right,Bottom'
$setupGrid.AllowUserToAddRows = $false
$setupGrid.AutoSizeColumnsMode = 'Fill'
$setupTab.Controls.Add($setupGrid)

$setupButtons = New-Object System.Windows.Forms.Panel
$setupButtons.Dock = 'Bottom'
$setupButtons.Height = 44
$setupTab.Controls.Add($setupButtons)
$setupButtons.BringToFront()

$setupSaveButton = New-Button '時間割として保存' 8 $setupButtons

$defaultTimes = @(
    @('08:50','10:20'), @('10:30','12:00'), @('13:00','14:30'), @('14:40','16:10'),
    @('16:20','17:50'), @('18:00','19:30'), @('19:40','21:10'), @('21:20','22:50')
)

$makeTableButton.Add_Click({
    $setupGrid.Columns.Clear()
    $setupGrid.Columns.Add('period', 'コマ') | Out-Null
    $setupGrid.Columns.Add('start', '開始') | Out-Null
    $setupGrid.Columns.Add('end', '終了') | Out-Null
    for ($i = 0; $i -lt $dayKeys.Count; $i++) {
        $setupGrid.Columns.Add($dayKeys[$i], $dayLabels[$i]) | Out-Null
    }
    for ($p = 1; $p -le [int]$periodCountBox.Value; $p++) {
        $t = $defaultTimes[$p - 1]
        $setupGrid.Rows.Add($p, $t[0], $t[1], '', '', '', '', '') | Out-Null
    }
})

$setupSaveButton.Add_Click({
    if ($setupGrid.Rows.Count -eq 0) {
        [System.Windows.Forms.MessageBox]::Show('先に「表を作る」を押してください。', 'セットアップ') | Out-Null
        return
    }
    if (Test-Path $timetableCsv) {
        $ans = [System.Windows.Forms.MessageBox]::Show(
            'timetable.csv が既にあります。上書きしますか？', 'セットアップ', 'YesNo')
        if ($ans -ne 'Yes') { return }
    }
    $known = @(Read-Bookmarks | ForEach-Object { $_.name })
    $lines = @('period,start,end,Mon,Tue,Wed,Thu,Fri')
    $warnings = @()
    foreach ($row in $setupGrid.Rows) {
        if ($row.IsNewRow) { continue }
        $cells = @()
        for ($c = 0; $c -lt 8; $c++) {
            $v = $row.Cells[$c].Value
            $cells += $(if ($v) { ([string]$v).Trim() } else { '' })
        }
        for ($c = 3; $c -lt 8; $c++) {
            if ($cells[$c] -and $known -notcontains $cells[$c]) {
                $warnings += "'$($cells[$c])' は bookmarks.csv にありません"
            }
        }
        $lines += ($cells -join ',')
    }
    [System.IO.File]::WriteAllLines($timetableCsv, $lines, (New-Object System.Text.UTF8Encoding($false)))
    Load-TimetableGrid
    Update-NowNext
    $msg = 'timetable.csv に保存しました。'
    if ($warnings.Count -gt 0) { $msg += "`n`n注意:`n" + ($warnings -join "`n") }
    [System.Windows.Forms.MessageBox]::Show($msg, 'セットアップ') | Out-Null
})

Load-BookmarksGrid
Load-TimetableGrid
Update-NowNext

[void]$form.ShowDialog()
