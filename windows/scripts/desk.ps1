# Helpers for trying the prototype on a throwaway Windows machine. They click, press keys, restart Explorer
# and change the display, so they refuse to run anywhere but on GitHub's.
$ErrorActionPreference = "Stop"
if (!$env:GITHUB_ACTIONS) { throw "This takes over the desktop. It is only for GitHub's machines." }

Add-Type -ReferencedAssemblies System.Drawing, System.Windows.Forms @"
using System; using System.Text; using System.Drawing; using System.Collections.Generic; using System.Runtime.InteropServices;
public static class Desk {
    delegate bool Each(IntPtr w, IntPtr p);
    public struct Rect { public int L, T, R, B; }
    [StructLayout(LayoutKind.Sequential)] struct Basic { public long Created, Accessed, Written, Changed; public uint Attributes; }
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)] struct Mode {
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string Name; public short Spec, Driver, Size, Extra; public int Fields;
        public int X, Y, Orientation, Output; public short Color, Duplex, YRes, TT, Collate; [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string Form;
        public short LogPixels; public int Bits, Width, Height, Flags, Hz, A, B, C, D, E, F, G, H; }
    [DllImport("user32.dll")] static extern bool EnumWindows(Each f, IntPtr p);
    [DllImport("user32.dll")] static extern IntPtr GetWindow(IntPtr w, uint how);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassName(IntPtr w, StringBuilder s, int n);
    [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr w, out Rect r);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr w);
    [DllImport("user32.dll")] static extern bool ShowWindow(IntPtr w, int how);
    [DllImport("user32.dll")] static extern int GetWindowLong(IntPtr w, int i);
    [DllImport("user32.dll")] static extern bool SetProcessDpiAwarenessContext(IntPtr c);
    [DllImport("user32.dll")] static extern bool SetCursorPos(int x, int y);
    [DllImport("user32.dll")] static extern void mouse_event(uint f, int x, int y, uint d, UIntPtr e);
    [DllImport("user32.dll")] static extern void keybd_event(byte k, byte s, uint f, UIntPtr e);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern IntPtr FindWindowW(string c, string t);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern IntPtr FindWindowExW(IntPtr p, IntPtr a, string c, string t);
    [DllImport("user32.dll")] static extern IntPtr SendMessageTimeoutW(IntPtr w, uint m, IntPtr a, IntPtr b, uint f, uint ms, out IntPtr r);
    [DllImport("shell32.dll", CharSet = CharSet.Unicode, PreserveSig = false)] static extern void SHSetKnownFolderPath(ref Guid id, uint f, IntPtr t, string p);
    [DllImport("shell32.dll", CharSet = CharSet.Unicode, PreserveSig = false)] static extern void SHCreateItemFromParsingName(string p, IntPtr c, ref Guid id, out IntPtr o);
    [DllImport("shell32.dll", PreserveSig = false)] static extern void SHCreateShellItemArrayFromShellItem(IntPtr i, ref Guid id, out IntPtr o);
    [ComImport, Guid("B92B56A9-8B55-4E14-9A89-0199BBB6F93B"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)] interface Wallpapers {
        void A(); void B(); void C(); void D(); void E(); void F(); void G(); void H(); void I(); void SetSlideshow(IntPtr items); void J();
        void SetSlideshowOptions(int options, uint ms); void K(); void AdvanceSlideshow([MarshalAs(UnmanagedType.LPWStr)] string monitor, int direction); }
    [DllImport("user32.dll")] public static extern bool PostMessageW(IntPtr w, uint m, IntPtr a, IntPtr b);
    [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern bool SystemParametersInfoW(uint a, uint b, string p, uint f);
    [DllImport("user32.dll")] static extern bool SystemParametersInfoW(uint a, uint b, IntPtr p, uint f);
    [DllImport("user32.dll")] static extern bool SetForegroundWindow(IntPtr w);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern bool EnumDisplaySettingsW(string d, int i, ref Mode m);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int ChangeDisplaySettingsW(ref Mode m, uint f);
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode)] static extern IntPtr CreateFileW(string p, uint a, uint s, IntPtr x, uint c, uint f, IntPtr t);
    [DllImport("kernel32.dll")] static extern bool SetFileInformationByHandle(IntPtr h, int k, ref Basic b, int n);
    [DllImport("kernel32.dll")] static extern bool GetFileInformationByHandleEx(IntPtr h, int k, out Basic b, int n);
    [DllImport("kernel32.dll")] static extern bool CloseHandle(IntPtr h);
    [DllImport("user32.dll")] static extern int GetDisplayConfigBufferSizes(uint f, out uint p, out uint m);
    [DllImport("user32.dll")] static extern int QueryDisplayConfig(uint f, ref uint p, [Out] byte[] pa, ref uint m, [Out] byte[] ma, IntPtr t);
    [DllImport("user32.dll")] static extern int DisplayConfigGetDeviceInfo(byte[] b);
    [DllImport("user32.dll")] static extern int DisplayConfigSetDeviceInfo(byte[] b);
    [DllImport("user32.dll")] static extern uint GetDpiForWindow(IntPtr w);

    static Desk() { SetProcessDpiAwarenessContext((IntPtr)(-4)); }
    static string Class(IntPtr w) { var s = new StringBuilder(200); GetClassName(w, s, 200); return s.ToString(); }

    static void Tell(IntPtr w, int depth, StringBuilder o) {
        Rect r; GetWindowRect(w, out r);
        o.AppendLine(new string(' ', depth * 2) + Class(w) + (IsWindowVisible(w) ? "" : " (hidden)")
            + string.Format(" {0},{1} {2}x{3} ex={4:X8}", r.L, r.T, r.R - r.L, r.B - r.T, GetWindowLong(w, -20)));
        if (depth < 3) for (var c = GetWindow(w, 5); c != IntPtr.Zero; c = GetWindow(c, 2)) Tell(c, depth + 1, o);
    }
    /// The desktop's windows and ours, and visible ones without what's in them, front to back.
    public static string Windows() {
        var o = new StringBuilder();
        EnumWindows((w, p) => {
            var n = Class(w);
            if (n == "Progman" || n == "KudzuPlants" || (n == "WorkerW" && FindWindowExW(w, IntPtr.Zero, "SHELLDLL_DefView", null) != IntPtr.Zero)) Tell(w, 0, o);
            else if (IsWindowVisible(w)) Tell(w, 9, o);
            return true;
        }, IntPtr.Zero);
        return o.ToString();
    }
    /// Puts away whatever the machine's own agent and setup leave open.
    public static void Clear() {
        EnumWindows((w, p) => {
            var n = Class(w); Rect r; GetWindowRect(w, out r);
            if (!IsWindowVisible(w) || r.R - r.L < 50) return true;
            if (n == "#32770") PostMessageW(w, 0x10, IntPtr.Zero, IntPtr.Zero);
            else if (n == "ConsoleWindowClass" || n == "CASCADIA_HOSTING_WINDOW_CLASS" || n == "Shell_OOBEProxy") ShowWindow(w, 0);
            return true;
        }, IntPtr.Zero);
    }
    public static void Picture(string path) {
        Rect a; GetWindowRect(FindWindowW("Progman", null), out a);
        if (a.R <= a.L) { a.R = 1024; a.B = 768; }
        using (var b = new Bitmap(a.R - a.L, a.B - a.T)) {
            using (var g = Graphics.FromImage(b)) g.CopyFromScreen(new Point(a.L, a.T), Point.Empty, b.Size);
            b.Save(path, System.Drawing.Imaging.ImageFormat.Png);
        }
    }
    public static void Click(int x, int y, int times, bool right) {
        SetCursorPos(x, y); System.Threading.Thread.Sleep(80);
        for (int i = 0; i < times; i++) { mouse_event(right ? 8u : 2u, 0, 0, 0, UIntPtr.Zero); mouse_event(right ? 16u : 4u, 0, 0, 0, UIntPtr.Zero); System.Threading.Thread.Sleep(60); }
    }
    public static void Drag(int x, int y, int tx, int ty) {
        SetCursorPos(x, y); mouse_event(2, 0, 0, 0, UIntPtr.Zero);
        for (int i = 1; i <= 20; i++) { SetCursorPos(x + (tx - x) * i / 20, y + (ty - y) * i / 20); System.Threading.Thread.Sleep(25); }
        mouse_event(4, 0, 0, 0, UIntPtr.Zero);
    }
    public static void Aim(int x, int y) { SetCursorPos(x, y); }
    public static void Keys(params byte[] keys) {
        foreach (var k in keys) keybd_event(k, 0, 0, UIntPtr.Zero);
        Array.Reverse(keys);
        foreach (var k in keys) keybd_event(k, 0, 2, UIntPtr.Zero);
    }
    public static string Front() { return Class(GetForegroundWindow()); }
    static IntPtr View() {
        var v = FindWindowExW(FindWindowW("Progman", null), IntPtr.Zero, "SHELLDLL_DefView", null);
        for (var w = IntPtr.Zero; v == IntPtr.Zero && (w = FindWindowExW(IntPtr.Zero, w, "WorkerW", null)) != IntPtr.Zero;) v = FindWindowExW(w, IntPtr.Zero, "SHELLDLL_DefView", null);
        return v;
    }
    static IntPtr List() { return FindWindowExW(View(), IntPtr.Zero, "SysListView32", null); }
    /// -1 if Explorer doesn't answer.
    static int Ask(IntPtr w, uint m, int a) { IntPtr r; return SendMessageTimeoutW(w, m, (IntPtr)a, IntPtr.Zero, 2, 3000, out r) == IntPtr.Zero ? -1 : (int)r; }
    /// What "Show desktop icons" in the desktop's own menu does.
    public static void ToggleIcons() { Ask(View(), 0x111, 0x7402); }
    public static uint Dpi() { return GetDpiForWindow(View()); }
    /// How many icons are selected.
    public static int Selected() { return Ask(List(), 0x1032, 0); }
    public static int Icons() { return Ask(List(), 0x1004, 0); }
    /// Left to right, top to bottom, of each window of ours.
    public static string Plants() {
        var o = new StringBuilder();
        Each look = (w, p) => { if (Class(w) == "KudzuPlants") { Rect r; GetWindowRect(w, out r); o.Append((IsWindowVisible(w) ? "" : "hidden ") + r.L + "," + r.T + " " + (r.R - r.L) + "x" + (r.B - r.T) + "; "); } return true; };
        EnumWindows(look, IntPtr.Zero);
        for (var c = GetWindow(FindWindowW("Progman", null), 5); c != IntPtr.Zero; c = GetWindow(c, 2)) look(c, IntPtr.Zero);
        return o.Length == 0 ? "none" : o.ToString();
    }
    /// Windows Server has animations off.
    public static void Animate() { SystemParametersInfoW(0x1043, 0, (IntPtr)1, 3); }
    /// Brings a window to the front by its title.
    public static bool Reveal(string title) {
        var w = FindWindowW(null, title); if (w == IntPtr.Zero) return false;
        ShowWindow(w, 5); SetForegroundWindow(w); return IsWindowVisible(w);
    }
    public static bool Wallpaper(string path) { return SystemParametersInfoW(20, 0, path, 3); }
    /// Starts a slideshow of a folder's pictures, and then goes on to the next one.
    public static void Slideshow(string folder) {
        var w = (Wallpapers)Activator.CreateInstance(Type.GetTypeFromCLSID(new Guid("C2CF3110-460E-4FC1-B9D0-8A1C0C9CC4BD")));
        if (folder == null) { w.AdvanceSlideshow(null, 0); return; }
        Guid item = new Guid("43826D1E-E718-42EE-BC55-A1E261C37BFE"), array = new Guid("B63EA76D-1F85-456F-A19C-48159EFA858B"); IntPtr i, a;
        SHCreateItemFromParsingName(folder, IntPtr.Zero, ref item, out i); SHCreateShellItemArrayFromShellItem(i, ref array, out a);
        w.SetSlideshow(a); w.SetSlideshowOptions(0, 60000);
    }
    /// Puts the desktop folder somewhere else, as OneDrive does.
    public static void MoveDesktop(string path) { var id = new Guid("B4BFCC3A-DB2C-424C-B029-7FE99A87C641"); SHSetKnownFolderPath(ref id, 0, IntPtr.Zero, path); }
    /// Whether Calculator's dark square fills exactly this much of a picture, to the pixel.
    public static bool IsTile(string path, int x, int y, int side) {
        using (var b = new Bitmap(path)) {
            Func<int, int, bool> dark = (i, j) => { if (i < 0 || j < 0) return false; var c = b.GetPixel(i, j); return Math.Abs(c.R - 70) < 14 && Math.Abs(c.G - 70) < 14 && Math.Abs(c.B - 70) < 14; };
            int m = side / 2, e = side - 1;
            return dark(x + m, y) && dark(x, y + m) && dark(x + e, y + m) && dark(x + m, y + e) && !dark(x + m, y - 1) && !dark(x - 1, y + m) && !dark(x + side, y + m) && !dark(x + m, y + side);
        }
    }
    public static int Resolution(int w, int h) {
        var m = new Mode(); m.Size = (short)Marshal.SizeOf(typeof(Mode));
        for (int i = 0; EnumDisplaySettingsW(null, i, ref m); i++) if (m.Width == w && m.Height == h) return ChangeDisplaySettingsW(ref m, 0);
        return -99;
    }
    static void Put(byte[] b, int at, int v) { BitConverter.GetBytes(v).CopyTo(b, at); }
    /// Sets the main display's scale the way Settings does, by the step on the list of allowed ones.
    public static string Scale(int percent) {
        uint np, nm; GetDisplayConfigBufferSizes(2, out np, out nm);
        var paths = new byte[np * 72]; var modes = new byte[nm * 64];
        if (QueryDisplayConfig(2, ref np, paths, ref nm, modes, IntPtr.Zero) != 0) return "no displays";
        int[] all = { 100, 125, 150, 175, 200, 225, 250, 300, 350, 400, 450, 500 };
        var get = new byte[32]; Put(get, 0, -3); Put(get, 4, 32); Array.Copy(paths, 0, get, 8, 12);
        int e = DisplayConfigGetDeviceInfo(get); if (e != 0) return "scale unknown: " + e;
        int least = BitConverter.ToInt32(get, 20), now = BitConverter.ToInt32(get, 24), most = BitConverter.ToInt32(get, 28);
        int want = Array.IndexOf(all, percent) + least;
        var set = new byte[24]; Put(set, 0, -4); Put(set, 4, 24); Array.Copy(paths, 0, set, 8, 12); Put(set, 20, want);
        return want > most ? "not allowed, most is " + all[most - least] : "set " + DisplayConfigSetDeviceInfo(set) + ", was " + all[now - least];
    }
    [DllImport("ntdll.dll")] static extern int NtSuspendProcess(IntPtr p);
    [DllImport("ntdll.dll")] static extern int NtResumeProcess(IntPtr p);
    public static void Freeze(IntPtr process, bool on) { if (on) NtSuspendProcess(process); else NtResumeProcess(process); }
    static IntPtr Open(string p, bool write) { return CreateFileW(p, write ? 0x180u : 0x80u, 7, IntPtr.Zero, 3, 0x02000000, IntPtr.Zero); }
    /// All four dates, the one Windows hides included.
    public static void Age(string path, double days) {
        var h = Open(path, true); long t = DateTime.UtcNow.AddDays(-days).ToFileTimeUtc();
        var b = new Basic { Created = t, Accessed = t, Written = t, Changed = t }; bool ok = SetFileInformationByHandle(h, 0, ref b, Marshal.SizeOf(typeof(Basic))); CloseHandle(h);
        if (!ok) throw new Exception("Can't age " + path);
    }
    public static double[] Ages(string path) {
        var h = Open(path, false); Basic b; GetFileInformationByHandleEx(h, 0, out b, Marshal.SizeOf(typeof(Basic))); CloseHandle(h);
        long now = DateTime.UtcNow.ToFileTimeUtc(); Func<long, double> d = t => Math.Round((now - t) / 864e9, 2);
        return new[] { d(b.Created), d(b.Written), d(b.Changed), d(b.Accessed) };
    }
}
"@

$desktop = [Environment]::GetFolderPath("Desktop")
$public = [Environment]::GetFolderPath("CommonDesktopDirectory")

function Say($text) { "[$((Get-Date).ToString('HH:mm:ss'))] $text" | Tee-Object -Append (Join-Path $script:Out "notes.txt") | Out-Host }
function Shoot($name) { [Desk]::Picture((Join-Path $script:Out "$name.png")); Say "picture $name; plants: $([Desk]::Plants())" }

function Set-Key($path, $name, $value) { New-Item -Force $path | Out-Null; Set-ItemProperty $path $name $value -Type DWord }
$script:Failed = 0
[Desk]::Animate()
function Check($what, $ok) { if (!$ok) { $script:Failed++ }; Say "$(if ($ok) { 'ok    ' } else { 'FAILED' }) $what" }

function Clear-Desk {
    # Something on the machine keeps asking to install Linux, in front of everything.
    $wsl = "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\wsl.exe"; New-Item -Force $wsl | Out-Null; Set-ItemProperty $wsl Debugger "$env:windir\System32\systray.exe"
    Set-Key "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer" "NoDriveTypeAutoRun" 255
    # Windows 11 asks about privacy before it shows the desktop, and again whenever Explorer starts.
    Set-Key "HKLM:\SOFTWARE\Policies\Microsoft\Windows\OOBE" "DisablePrivacyExperience" 1
    Set-Key "HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\UserProfileEngagement" "ScoobeSystemSettingEnabled" 0
    Set-Key "HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\AutoplayHandlers" "DisableAutoplay" 1
    Get-Process | Where-Object { $_.Name -match "OOBE|^WWAHost$|FirstLogonAnim" } | Stop-Process -Force -ErrorAction SilentlyContinue
    Get-Process wsl -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
    Start-Sleep 1
    [Desk]::Clear(); Start-Sleep 1; [Desk]::Clear()
    [Desk]::Keys(0x1B); Start-Sleep 1   # the Start menu
    [Desk]::Click(1000, 600, 1, $false)
}

# Made up, one for every stage: name and days since anyone cared.
$files = [ordered]@{
    "Fresh.txt" = 2; "Shopping list.txt" = 9; "Holiday" = 16; "Budget.xlsx" = 34; "Old project" = 55; "Sunset.png" = 92; "Someday" = 110; "Notes.txt" = 160; "Archive.zip" = 400
}
function New-Files {
    foreach ($name in $files.Keys) {
        $path = Join-Path $desktop $name
        if ($name -notmatch "\.") { New-Item -ItemType Directory $path | Out-Null }
        elseif ($name -match "png$") {
            $b = New-Object Drawing.Bitmap 320, 200; $g = [Drawing.Graphics]::FromImage($b); $g.Clear("Coral"); $g.FillEllipse([Drawing.Brushes]::Gold, 110, 60, 100, 100); $b.Save($path); $g.Dispose(); $b.Dispose()
        } else { "Made up for a test." | Set-Content $path }
        [Desk]::Age($path, $files[$name])
    }
    "Made up for a test." | Set-Content (Join-Path $public "For everyone.txt"); [Desk]::Age((Join-Path $public "For everyone.txt"), 120)
    $shell = New-Object -ComObject WScript.Shell
    $s = $shell.CreateShortcut((Join-Path $desktop "Calculator.lnk")); $s.TargetPath = "$env:windir\System32\calc.exe"; $s.Save()
    [Desk]::Age((Join-Path $desktop "Calculator.lnk"), 70)
}

# Starts Explorer again and waits until every file is there.
function Restart-Explorer {
    Stop-Process -Name explorer -Force; Start-Sleep 2
    if (!(Get-Process explorer -ErrorAction SilentlyContinue)) { Start-Process explorer }
    $all = @(Get-ChildItem $desktop, $public).Count
    foreach ($i in 1..30) { Start-Sleep 1; if ([Desk]::Icons() -ge $all) { break } }
    Clear-Desk; Say "Explorer shows $([Desk]::Icons()) icons for $all files"
}

# An ordinary window to put in front of the desktop.
function Start-Window($x, $y, $w, $h) {
    $code = "Add-Type -A System.Windows.Forms; `$f = New-Object Windows.Forms.Form -Property @{ Text = 'An ordinary window'; StartPosition = 'Manual'; Left = $x; Top = $y; Width = $w; Height = $h }; [void]`$f.ShowDialog()"
    $p = Start-Process powershell -PassThru -WindowStyle Hidden -ArgumentList "-NoProfile", "-EncodedCommand", ([Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($code)))
    foreach ($i in 1..20) { Start-Sleep 1; if ([Desk]::Reveal("An ordinary window")) { break } }
    Start-Sleep 1; [Desk]::Click(($x + $w / 2), ($y + $h / 2), 1, $false); Start-Sleep 1
    Check "an ordinary window is in front" ([Desk]::Front() -match "WindowsForms")
    $p
}

$script:app = $null
function Start-Kudzu { $script:app = Start-Process $script:Exe -PassThru -ArgumentList (@("--log", (Join-Path $script:Out "log.txt")) + $args); $null = $script:app.Handle }
function Tell-Kudzu($what) { $null = [Desk]::PostMessageW([Desk]::FindWindowW("KudzuMain", [NullString]::Value), 0x111, [IntPtr]$what, [IntPtr]0) }
function Stop-Kudzu { Tell-Kudzu 3; if (!$script:app.WaitForExit(5000)) { Say "It didn't quit"; $script:app.Kill() } else { Say "Quit with $($script:app.ExitCode)" } }

# Where Kudzu saw an icon last, from its own notes: left, top and side.
function Read-Log { Get-Content (Join-Path $script:Out "log.txt") -Encoding UTF8 }
function Find-Frame($name) {
    $line = Read-Log | Where-Object { $_ -match " icon -?\d+,-?\d+ \d+px .*\) $([regex]::Escape($name))$" } | Select-Object -Last 1
    if ($line -notmatch " icon (-?\d+),(-?\d+) (\d+)px") { throw "Kudzu never saw $name" }
    [int]$Matches[1]; [int]$Matches[2]; [int]$Matches[3]
}
function Find-Icon($name) { $f = Find-Frame $name; [int]($f[0] + $f[2] / 2); [int]($f[1] + $f[2] / 2) }
# Everything about the files that Kudzu must leave alone.
function Get-State { Get-ChildItem $desktop, $public -Force | ForEach-Object { "$($_.FullName) $($_.Length) $($_.Attributes) $($_.CreationTimeUtc.Ticks) $($_.LastWriteTimeUtc.Ticks)" } | Out-String }
