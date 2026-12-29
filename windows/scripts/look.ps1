# Writes down what desktop this machine has and takes a picture of it.
#   look.ps1 -Out folder [-Name picture]
param([Parameter(Mandatory)][string]$Out, [string]$Name = "desktop", [switch]$PictureOnly)
$ErrorActionPreference = "Stop"
New-Item -ItemType Directory -Force $Out | Out-Null

Add-Type -ReferencedAssemblies System.Drawing, System.Windows.Forms @"
using System; using System.Text; using System.Drawing; using System.Runtime.InteropServices;
public static class Look {
    delegate bool Each(IntPtr w, IntPtr p);
    struct Rect { public int L, T, R, B; }
    [DllImport("user32.dll")] static extern bool EnumWindows(Each f, IntPtr p);
    [DllImport("user32.dll")] static extern IntPtr GetWindow(IntPtr w, uint how);
    [DllImport("user32.dll")] static extern int GetClassName(IntPtr w, StringBuilder s, int n);
    [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr w, out Rect r);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr w);
    [DllImport("user32.dll")] static extern int GetWindowLong(IntPtr w, int i);
    [DllImport("user32.dll")] static extern bool SetProcessDpiAwarenessContext(IntPtr c);
    public static void RealPixels() { SetProcessDpiAwarenessContext((IntPtr)(-4)); }
    // Class names only: titles could say anything.
    static void Tell(IntPtr w, int depth, StringBuilder o) {
        var name = new StringBuilder(200); GetClassName(w, name, 200);
        Rect r; GetWindowRect(w, out r);
        o.AppendLine(new string(' ', depth * 2) + name + (IsWindowVisible(w) ? "" : " (hidden)")
            + string.Format(" {0},{1} {2}x{3} ex={4:X8}", r.L, r.T, r.R - r.L, r.B - r.T, GetWindowLong(w, -20)));
        if (depth < 4) for (var c = GetWindow(w, 5); c != IntPtr.Zero; c = GetWindow(c, 2)) Tell(c, depth + 1, o);
    }
    /// Visible windows and everything that belongs to the desktop, front to back.
    public static string Windows() {
        var o = new StringBuilder();
        EnumWindows((w, p) => {
            var name = new StringBuilder(200); GetClassName(w, name, 200);
            var n = name.ToString();
            if (IsWindowVisible(w) || n == "Progman" || n == "WorkerW") Tell(w, 0, o);
            return true;
        }, IntPtr.Zero);
        return o.ToString();
    }
    public static void Picture(string path) {
        var all = System.Windows.Forms.SystemInformation.VirtualScreen;
        using (var b = new Bitmap(all.Width, all.Height)) {
            using (var g = Graphics.FromImage(b)) g.CopyFromScreen(all.Location, Point.Empty, all.Size);
            b.Save(path, System.Drawing.Imaging.ImageFormat.Png);
        }
    }
}
"@
[Look]::RealPixels()
[Look]::Picture((Join-Path $Out "$Name.png"))
if ($PictureOnly) { return }

$v = Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion"
@(
    "Windows: $((Get-CimInstance Win32_OperatingSystem).Caption) $($v.DisplayVersion) build $($v.CurrentBuild).$($v.UBR)"
    "Session: $((Get-Process -Id $PID).SessionId), interactive: $([Environment]::UserInteractive)"
    "Explorer: $((Get-Process explorer -ErrorAction SilentlyContinue | ForEach-Object { 'session ' + $_.SessionId }) -join ', ')"
    "Displays: $(([System.Windows.Forms.Screen]::AllScreens | ForEach-Object { $_.Bounds }) -join ' ')"
    "Graphics: $((Get-CimInstance Win32_VideoController).Name -join ', ')"
    "Last access times: $(fsutil behavior query disablelastaccess)"
    "Desktop folder is the usual one: $([Environment]::GetFolderPath('Desktop') -eq (Join-Path $env:USERPROFILE 'Desktop'))"
    ""
    [Look]::Windows()
) | Tee-Object (Join-Path $Out "$Name.txt")
