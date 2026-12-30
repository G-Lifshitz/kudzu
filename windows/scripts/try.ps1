# Tries the prototype on a real desktop and takes pictures. What: stages, layers, scales, ages or cost.
param([Parameter(Mandatory)][string]$What, [Parameter(Mandatory)][string]$Exe, [Parameter(Mandatory)][string]$Out)
New-Item -ItemType Directory -Force $Out | Out-Null
$script:Out = (Resolve-Path $Out).Path; $script:Exe = (Resolve-Path $Exe).Path
. "$PSScriptRoot\desk.ps1"
Clear-Desk
New-Files
if ($What -ne "cost") { Restart-Explorer }

switch ($What) {
"stages" {
    [void][Desk]::Resolution(1280, 1024); Start-Sleep 2
    Shoot "before"; $state = Get-State
    Start-Kudzu; Start-Sleep 5; Shoot "stages"
    Check "every file's icon was found" (!($files.Keys + "For everyone.txt" + "Calculator.lnk" | Where-Object { !(Find-Frame $_) }))
    # Clicks go through the plants.
    $at = Find-Icon "Notes.txt"
    [Desk]::Click(700, 500, 1, $false); Start-Sleep 1; $none = [Desk]::Selected()
    [Desk]::Click($at[0], $at[1], 1, $false); Start-Sleep 1; Shoot "clicked"
    Check "a click goes through a plant to its icon (selected $none, then $([Desk]::Selected()))" ($none -eq 0 -and [Desk]::Selected() -eq 1)
    [Desk]::Click($at[0], $at[1], 1, $true); Start-Sleep 2; Shoot "right-clicked"; [Desk]::Keys(0x1B); Start-Sleep 1
    Check "nothing about the files has changed" ($state -eq (Get-State))
    # Moving an icon takes its plant along.
    $at = Find-Icon "Someday"
    [Desk]::Drag($at[0], $at[1], 760, 420); Start-Sleep 2; Shoot "dragged"; $to = Find-Icon "Someday"
    Check "a plant follows its icon ($at to $to)" ([Math]::Abs($to[0] - 760) -lt 80 -and [Math]::Abs($to[1] - 420) -lt 80)
    # Files that come, change and go.
    New-Item -ItemType Directory (Join-Path $desktop "Another") | Out-Null; [Desk]::Age((Join-Path $desktop "Another"), 140); Start-Sleep 2
    "More." | Add-Content (Join-Path $desktop "Archive.zip"); Start-Sleep -Milliseconds 1700; Shoot "blooming"; Start-Sleep 3
    Check "a file that comes is found" (Find-Frame "Another")
    Check "a file that's dealt with blooms" (Read-Log | Where-Object { $_ -match " bloom for .*Archive" })
    Remove-Item (Join-Path $desktop "Shopping list.txt"); Start-Sleep 4; Shoot "changed"
    $window = Start-Window 0 0 700 900; "More." | Add-Content (Join-Path $desktop "Notes.txt"); Start-Sleep 3; Shoot "covered"
    Check "nothing blooms behind a window" (Read-Log | Where-Object { $_ -match "covered, so no bloom for .*Notes" })
    Stop-Process $window -Force; Start-Sleep 1
    Tell-Kudzu 2; Start-Sleep 3; Shoot "all-old"
    Tell-Kudzu 1; Start-Sleep 2; Shoot "hidden"; Check "Hide Plants hides them" ([Desk]::Plants() -eq "none")
    Tell-Kudzu 1; Start-Sleep 2; Tell-Kudzu 2; Start-Sleep 2; Shoot "shown-again"; Check "Show Plants shows them" ([Desk]::Plants() -match "^-?\d")
    $tray = [Desk]::FindWindowW("KudzuMain", [NullString]::Value)
    $null = [Desk]::PostMessageW($tray, 0x8001, [IntPtr]((600 -shl 16) -bor 900), [IntPtr]0x7B); Start-Sleep 1; Shoot "menu"; [Desk]::Keys(0x1B); Start-Sleep 1
    Stop-Kudzu; Start-Sleep 1; Shoot "after"; Check "nothing is left behind" ([Desk]::Plants() -eq "none" -and $script:app.ExitCode -eq 0)
}
"layers" {
    function Check-Plants($name) { Shoot $name; Check "plants are there: $name" ([Desk]::Plants() -match "^-?\d") }
    Start-Kudzu; Start-Sleep 5; Check-Plants "1-start"; Say ([Desk]::Windows())
    $window = Start-Window 120 120 560 420; Check-Plants "2-window"
    [Desk]::Keys(0x5B, 0x44); Start-Sleep 2; Check-Plants "3-win-d"; Say ([Desk]::Windows())
    [Desk]::Click(800, 500, 1, $false); Start-Sleep 1; Check-Plants "4-desktop-clicked"
    [Desk]::Keys(0x5B, 0x44); Start-Sleep 2; Check-Plants "5-win-d-again"
    Stop-Process $window -Force
    $pictures = Get-ChildItem "$env:windir\Web" -Recurse -Filter *.jpg | Sort-Object Length -Descending | Select-Object -First 4
    [void][Desk]::Wallpaper($pictures[0].FullName); Start-Sleep 3; Check-Plants "6-wallpaper"
    $show = Join-Path $env:USERPROFILE "Slides"; New-Item -ItemType Directory $show | Out-Null; $i = 0; $pictures | ForEach-Object { Copy-Item $_.FullName (Join-Path $show "$($i++).jpg") }
    try { [Desk]::Slideshow($show); Start-Sleep 3; [Desk]::Slideshow([NullString]::Value); Start-Sleep -Milliseconds 400; Check-Plants "7-slideshow-changing"; Start-Sleep 3; Check-Plants "8-slideshow" } catch { Check "slideshow: $_" $false }
    # What if Kudzu ever hangs? Its window is tied to Explorer's, so the desktop has to go on working.
    $at = Find-Icon "Someday"; $other = Find-Icon "Notes.txt"
    [Desk]::Click($at[0], $at[1], 1, $false); Start-Sleep 1; Check "a click selects before the freeze" ([Desk]::Selected() -eq 1)
    [Desk]::Click(800, 500, 1, $false); Start-Sleep 1
    [Desk]::Freeze($script:app.Handle, $true); Start-Sleep 1
    [Desk]::Click($at[0], $at[1], 1, $false); Start-Sleep 2; Shoot "9-frozen"; $s = [Desk]::Selected(); Check "with Kudzu frozen, a click selects ($s)" ($s -eq 1)
    [Desk]::Click(800, 500, 1, $false); Start-Sleep 1; $s = [Desk]::Selected(); Check "and another one lets go ($s)" ($s -eq 0)
    $window = Start-Window 420 120 460 420; $front = [Desk]::Front()
    [Desk]::Click($other[0], $other[1], 1, $false); Start-Sleep 2; $s = [Desk]::Selected(); Shoot "10-frozen-window"; Check "from a window ($front) back to the desktop ($([Desk]::Front())), a click selects ($s)" ($s -eq 1)
    [Desk]::Keys(0x5B, 0x44); Start-Sleep 2; Shoot "11-frozen-win-d"; Stop-Process $window -Force
    [Desk]::Freeze($script:app.Handle, $false); Start-Sleep 1
    Restart-Explorer; Start-Sleep 4; Check-Plants "12-explorer-again"; Say ([Desk]::Windows())
    # A desktop folder that isn't where it usually is, as with OneDrive.
    $moved = Join-Path $env:USERPROFILE "OneDrive\Desktop"; New-Item -ItemType Directory -Force $moved | Out-Null
    Get-ChildItem $desktop | Move-Item -Destination $moved; [Desk]::MoveDesktop($moved); $desktop = $moved
    Get-ChildItem $moved | ForEach-Object { [Desk]::Age($_.FullName, 160) }
    Restart-Explorer; Start-Sleep 4; Check-Plants "13-moved-desktop"
    "More." | Add-Content (Join-Path $desktop "Archive.zip"); Start-Sleep 3
    Check "a file in a moved desktop folder is found, and blooms" (Read-Log | Where-Object { $_ -match " bloom for .*OneDrive.*Archive" })
    Stop-Kudzu
}
"scales" {
    [void][Desk]::Wallpaper(""); Start-Kudzu; Start-Sleep 4
    function Check-Scale($s, $name) {
        Shoot $name; Tell-Kudzu 1; Start-Sleep 1; Shoot "$name-bare"; $f = Find-Frame "Calculator.lnk"; Tell-Kudzu 1; Start-Sleep 1
        Check "${name}: Calculator is exactly at $f" ($f[2] -eq [int](48 * $s / 100) -and [Desk]::IsTile((Join-Path $script:Out "$name-bare.png"), $f[0], $f[1], $f[2]))
    }
    foreach ($s in 100, 125, 150, 175) {
        Say "$s%: resolution $([Desk]::Resolution(1920, 1080)), scale $([Desk]::Scale($s))"; Start-Sleep 5; Check-Scale $s "scale-$s"
    }
    foreach ($s in 175, 150) {
        [void][Desk]::Scale($s); Start-Sleep 2; Restart-Explorer; Start-Sleep 4; Check-Scale $s "scale-$s-new-explorer"
    }
    [Desk]::ToggleIcons(); Start-Sleep 2; Shoot "icons-hidden"; Check "no plants without icons" ([Desk]::Plants() -eq "none")
    [Desk]::ToggleIcons(); Start-Sleep 2; Shoot "icons-back"; Check "and back with them" ([Desk]::Plants() -match "^-?\d")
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
    Start-Sleep 3; $at = Find-Icon "Notes.txt"
    [Desk]::Click($at[0], $at[1], 1, $false); Start-Sleep 2; Tell "selected"
    [Desk]::Click($at[0], $at[1], 2, $false); Start-Sleep 5; Shoot "opened"; Tell "opened with a double-click"
    Get-Process | Where-Object Name -match "^notepad" | Stop-Process -Force; Start-Sleep 1
    [Desk]::Click($at[0], $at[1], 2, $false); Start-Sleep 4; Tell "opened that way once more"
    Get-Process | Where-Object Name -match "^notepad" | Stop-Process -Force; Start-Sleep 1
    $else = Find-Icon "For everyone.txt"; [Desk]::Click($else[0], $else[1], 2, $false); Start-Sleep 4
    Get-Process | Where-Object Name -match "^notepad" | Stop-Process -Force; Start-Sleep 1
    [Desk]::Click($at[0], $at[1], 2, $false); Start-Sleep 4; Tell "opened again after another document"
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
    Restart-Explorer; [void][Desk]::Resolution(1920, 1080); Start-Sleep 5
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
if ($script:Failed) { throw "$script:Failed checks failed" }
