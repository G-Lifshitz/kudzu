# Tries the prototype on a real desktop and takes pictures. What: stages, layers, scales, ages or cost.
param([Parameter(Mandatory)][string]$What, [Parameter(Mandatory)][string]$Exe, [Parameter(Mandatory)][string]$Out)
New-Item -ItemType Directory -Force $Out | Out-Null
$script:Out = (Resolve-Path $Out).Path; $script:Exe = (Resolve-Path $Exe).Path
. "$PSScriptRoot\desk.ps1"
Clear-Desk
New-Files
Start-Sleep 3

switch ($What) {
"stages" {
    [void][Desk]::Resolution(1280, 1024); Start-Sleep 2
    Shoot "before"
    Start-Kudzu; Start-Sleep 4
    Shoot "stages"
    # Clicks go through the plants.
    $at = Find-Icon "Notes.txt"
    [Desk]::Click(700, 500, 1, $false); Start-Sleep 1
    Say "selected before: $([Desk]::Selected())"
    [Desk]::Click($at[0], $at[1], 1, $false); Start-Sleep 1
    Say "selected after clicking a plant: $([Desk]::Selected())"
    Shoot "clicked"
    [Desk]::Click($at[0], $at[1], 1, $true); Start-Sleep 2; Shoot "right-clicked"; [Desk]::Keys(0x1B); Start-Sleep 1
    # Moving an icon takes its plant along.
    $at = Find-Icon "Someday"
    [Desk]::Drag($at[0], $at[1], 760, 420); Start-Sleep 2; Shoot "dragged"
    # Files that come, change and go.
    New-Item -ItemType Directory (Join-Path $desktop "Another") | Out-Null; [Desk]::Age((Join-Path $desktop "Another"), 140); Start-Sleep 2
    "More." | Add-Content (Join-Path $desktop "Archive.zip"); Start-Sleep -Milliseconds 1700; Shoot "blooming"; Start-Sleep 3
    Remove-Item (Join-Path $desktop "Shopping list.txt"); Start-Sleep 4; Shoot "changed"
    Tell-Kudzu 2; Start-Sleep 3; Shoot "all-old"
    Tell-Kudzu 1; Start-Sleep 2; Shoot "hidden"
    Tell-Kudzu 1; Start-Sleep 2; Tell-Kudzu 2; Start-Sleep 2; Shoot "shown-again"
    $tray = [Desk]::FindWindowW("KudzuMain", [NullString]::Value)
    $null = [Desk]::PostMessageW($tray, 0x8001, [IntPtr]((600 -shl 16) -bor 900), [IntPtr]0x7B); Start-Sleep 1; Shoot "menu"; [Desk]::Keys(0x1B); Start-Sleep 1
    Stop-Kudzu; Start-Sleep 1; Shoot "after"
}
"layers" {
    Start-Kudzu; Start-Sleep 4; Shoot "1-start"; Say ([Desk]::Windows())
    $window = Start-Window 120 120 560 420; Start-Sleep 4; Shoot "2-window"
    [Desk]::Keys(0x5B, 0x44); Start-Sleep 2; Shoot "3-win-d"; Say ([Desk]::Windows())
    [Desk]::Click(800, 500, 1, $false); Start-Sleep 1; Shoot "4-desktop-clicked"
    [Desk]::Keys(0x5B, 0x44); Start-Sleep 2; Shoot "5-win-d-again"
    Stop-Process $window -Force
    $p = Get-ChildItem "$env:windir\Web" -Recurse -Filter *.jpg | Select-Object -Last 1; Say "wallpaper: $([Desk]::Wallpaper($p.FullName))"; Start-Sleep 3; Shoot "6-wallpaper"
    # What if Kudzu ever hangs? Its window is tied to Explorer's, so the desktop has to go on working.
    [Desk]::Click(800, 500, 1, $false); Start-Sleep 1; $at = Find-Icon "Someday"
    [Desk]::Freeze($script:app.Handle, $true); Start-Sleep 1
    [Desk]::Click($at[0], $at[1], 1, $false); Start-Sleep 2; Say "with Kudzu frozen, clicking an icon selects $([Desk]::Selected())"; Shoot "7-frozen"
    [Desk]::Freeze($script:app.Handle, $false); Start-Sleep 1
    Stop-Process -Name explorer -Force; Start-Sleep 2; Say "Explorer: $(@(Get-Process explorer -ErrorAction SilentlyContinue).Count) running; Kudzu gone: $($script:app.HasExited)"
    if (!(Get-Process explorer -ErrorAction SilentlyContinue)) { Start-Process explorer }
    Start-Sleep 6; Clear-Desk; Start-Sleep 4; Shoot "8-explorer-again"; Say ([Desk]::Windows())
    Stop-Kudzu
}
"scales" {
    Start-Kudzu; Start-Sleep 3
    foreach ($s in 100, 125, 150, 175) {
        Say "$s%: resolution $([Desk]::Resolution(1920, 1080)), scale $([Desk]::Scale($s))"; Start-Sleep 5; Shoot "scale-$s"
        Tell-Kudzu 1; Start-Sleep 1; Shoot "scale-$s-bare"; Tell-Kudzu 1
    }
    Stop-Process -Name explorer -Force; Start-Sleep 2; if (!(Get-Process explorer -ErrorAction SilentlyContinue)) { Start-Process explorer }
    Start-Sleep 5; Clear-Desk; Start-Sleep 4; Shoot "scale-175-new-explorer"; Tell-Kudzu 1; Start-Sleep 1; Shoot "scale-175-new-explorer-bare"; Tell-Kudzu 1
    [Desk]::ToggleIcons(); Start-Sleep 2; Shoot "icons-hidden"; [Desk]::ToggleIcons(); Start-Sleep 2; Shoot "icons-back"
    Stop-Kudzu
}
"ages" {
    Say "last access: $(fsutil behavior query disablelastaccess)"
    $path = Join-Path $desktop "Notes.txt"
    function Tell($did) {
        $d = [Desk]::Ages($path)
        $recent = Get-Item "$env:APPDATA\Microsoft\Windows\Recent\Notes*.lnk" -ErrorAction SilentlyContinue
        Say ("{0,-42} created {1,7} written {2,7} changed {3,7} accessed {4,7} in Recent {5}" -f $did, $d[0], $d[1], $d[2], $d[3], ($recent | ForEach-Object { "$($_.Name) $([Math]::Round(((Get-Date) - $_.LastWriteTime).TotalDays, 2))" }))
        [Desk]::Age($path, 160); $recent | ForEach-Object { $_.LastWriteTime = (Get-Date).AddDays(-160) }
    }
    Tell "nothing"
    Start-Kudzu; Start-Sleep 3; Tell "Kudzu looked"
    Get-Content $path | Out-Null; Start-Sleep 1; Tell "another program read it"
    if (Get-Command Start-MpScan -ErrorAction SilentlyContinue) { try { Start-MpScan -ScanType CustomScan -ScanPath $path; Tell "Defender scanned it" } catch { Say "Defender: $_" } }
    attrib +a $path; Tell "a backup flag was set"
    Rename-Item $path "Notes 2.txt"; Rename-Item (Join-Path $desktop "Notes 2.txt") "Notes.txt"; Tell "renamed and back"
    $else = Join-Path $env:USERPROFILE "Notes.txt"; Move-Item $path $else; Move-Item $else $path; Tell "moved away and back"
    Copy-Item $path $else; Remove-Item $path; Copy-Item $else $path; Remove-Item $else; Tell "a copy put in its place"
    $at = Find-Icon "Notes.txt"
    [Desk]::Click($at[0], $at[1], 1, $false); Start-Sleep 2; Tell "selected"
    [Desk]::Click($at[0], $at[1], 2, $false); Start-Sleep 5; Shoot "opened"; Tell "opened with a double-click"
    Get-Process | Where-Object Name -match "^notepad" | Stop-Process -Force; Start-Sleep 1
    [Desk]::Click($at[0], $at[1], 2, $false); Start-Sleep 4; Tell "opened that way once more"
    Get-Process | Where-Object Name -match "^notepad" | Stop-Process -Force; Start-Sleep 1
    Invoke-Item $path; Start-Sleep 4; Tell "opened by a script"
    Get-Process | Where-Object Name -match "^notepad" | Stop-Process -Force
    Start-Sleep 1
    function Counted { $k = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\UserAssist\{F4E57C4B-2036-45F0-A9AB-443BCFE33D9F}\Count"; [bool]((Get-Item $k -ErrorAction SilentlyContinue).Property -match "Pnyphyngbe\.yax") }
    Say "shortcut counted before: $(Counted)"
    [Desk]::Clear(); $at = Find-Icon "Calculator.lnk"; [Desk]::Click($at[0], $at[1], 2, $false); Start-Sleep 6; Say "shortcut counted after a double-click: $(Counted)"; Shoot "shortcut"
    $path = Join-Path $desktop "Old project"; $at = Find-Icon "Old project"
    [Desk]::Age($path, 55); [Desk]::Click($at[0], $at[1], 2, $false); Start-Sleep 4; $d = [Desk]::Ages($path)
    Say "folder opened with a double-click: created $($d[0]) written $($d[1]) changed $($d[2]) accessed $($d[3]) in Recent $(Test-Path "$env:APPDATA\Microsoft\Windows\Recent\Old project*.lnk")"
    Shoot "folder"
    Stop-Kudzu
}
"cost" {
    1..40 | ForEach-Object { $f = Join-Path $desktop "File $_.txt"; "x" | Set-Content $f; [Desk]::Age($f, 20 + $_ * 5) }
    [void][Desk]::Resolution(1920, 1080); Start-Sleep 5
    function Measure-Cost($name, $seconds) {
        $watched = @(Get-Process dwm, explorer) + @($script:app | Where-Object { $_ -and !$_.HasExited })
        $before = $watched | ForEach-Object { $_.Refresh(); $_.TotalProcessorTime.TotalMilliseconds }
        Start-Sleep $seconds
        $i = 0
        Say ("{0,-26}" -f $name + (($watched | ForEach-Object { $_.Refresh(); "{0} {1:N2}%" -f $_.Name, (($_.TotalProcessorTime.TotalMilliseconds - $before[$i++]) / $seconds / 10) }) -join ", ") + " of one core")
    }
    Start-Kudzu; Start-Sleep 8; Shoot "many"
    # Shown and hidden by turns, since the machine has its own ups and downs.
    1..2 | ForEach-Object {
        Measure-Cost "shown, standing still" 15
        Tell-Kudzu 1; Start-Sleep 1; Measure-Cost "hidden" 15; Tell-Kudzu 1; Start-Sleep 1
    }
    $script:app.Refresh()
    Say ("memory: private {0:N1} MB, working set {1:N1} MB; handles {2}, threads {3}" -f ($script:app.PrivateMemorySize64 / 1MB), ($script:app.WorkingSet64 / 1MB), $script:app.HandleCount, $script:app.Threads.Count)
    Say "bloom, 15 pictures a second:"
    $job = 1..4 | ForEach-Object { $f = Join-Path $desktop "File $($_ + 30).txt"; "y" | Add-Content $f }
    Measure-Cost "four blooming" 3
    Stop-Kudzu
}
}
Get-Content (Join-Path $script:Out "log.txt") -Encoding UTF8 | Where-Object { $_ -match "looked|tray|refused|no window|taskbar" } | Select-Object -Last 25
