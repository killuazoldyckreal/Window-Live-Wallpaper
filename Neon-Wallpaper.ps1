param(
    [switch]$RemoveScheduledTask,
    [string]$CloseWindowHandle
)

# Neon Wallpaper - MPV renderer using the Windows 11 raised-desktop layered-child approach.
# Windows PowerShell 5.1. MPV (mpv.exe + its adjacent DLLs) is required.
# The Neon Clock script is not modified or managed by this program.

$ErrorActionPreference = 'Stop'
$AppName = 'Neon Wallpaper'
$AppDir = Join-Path $env:APPDATA 'Neon-Wallpaper'
$SettingsPath = Join-Path $AppDir 'settings.json'
$LogPath = Join-Path $AppDir 'Neon-Wallpaper.log'
New-Item -ItemType Directory -Path $AppDir -Force | Out-Null

# This mode is launched separately with UAC elevation when the user chooses
# Remove task. It performs only the Task Scheduler deletion and never starts the UI.
if ($RemoveScheduledTask) {
    try {
        Add-Type -AssemblyName System.Windows.Forms
        $scriptLeaf = [IO.Path]::GetFileName($PSCommandPath)
        $wallpaperTasks = @(
            Get-ScheduledTask -ErrorAction Stop | Where-Object {
                $task = $_
                $nameMatch = ($task.TaskName -ieq 'Neon Wallpaper' -or $task.TaskName -ieq 'Neon-Wallpaper')
                $actionMatch = $false
                foreach ($action in @($task.Actions)) {
                    $actionText = ([string]$action.Execute) + ' ' + ([string]$action.Arguments)
                    if ($actionText -match '(?i)Neon[- ]Wallpaper(?:\.ps1)?' -or
                        ($scriptLeaf -and $actionText.IndexOf($scriptLeaf,[StringComparison]::OrdinalIgnoreCase) -ge 0)) {
                        $actionMatch = $true
                        break
                    }
                }
                $nameMatch -or $actionMatch
            }
        )

        if ($wallpaperTasks.Count -eq 0) {
            [System.Windows.Forms.MessageBox]::Show('No Neon Wallpaper scheduled task was found.','Neon Wallpaper','OK','Information') | Out-Null
            exit 0
        }

        $removed = 0
        $failed = @()
        foreach ($task in $wallpaperTasks) {
            try {
                Unregister-ScheduledTask -TaskName $task.TaskName -TaskPath $task.TaskPath -Confirm:$false -ErrorAction Stop
                $removed++
                Add-Content -LiteralPath $LogPath -Encoding UTF8 -Value ('{0} Removed scheduled task: {1}{2}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss.fff'),$task.TaskPath,$task.TaskName)
            } catch {
                $failed += ('{0}{1}: {2}' -f $task.TaskPath,$task.TaskName,$_.Exception.Message)
            }
        }

        if ($failed.Count -eq 0) {
            [System.Windows.Forms.MessageBox]::Show("$removed Neon Wallpaper scheduled task(s) successfully removed from Windows Task Scheduler.",'Neon Wallpaper','OK','Information') | Out-Null

            # Ask the original wallpaper host to close normally. Its FormClosing
            # handler stops MPV and disposes the tray icon before the process exits.
            if ($removed -gt 0 -and -not [string]::IsNullOrWhiteSpace($CloseWindowHandle)) {
                try {
                    if (-not ('NeonWallpaperCloseHost' -as [type])) {
                        Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class NeonWallpaperCloseHost {
    [DllImport("user32.dll", SetLastError=true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    public static extern bool PostMessage(IntPtr hwnd, uint message, IntPtr wParam, IntPtr lParam);
}
'@
                    }
                    $hwndValue = [Convert]::ToInt64($CloseWindowHandle,16)
                    $hostHwnd = New-Object IntPtr -ArgumentList $hwndValue
                    [void][NeonWallpaperCloseHost]::PostMessage($hostHwnd,0x0010,[IntPtr]::Zero,[IntPtr]::Zero) # WM_CLOSE
                } catch {
                    Add-Content -LiteralPath $LogPath -Encoding UTF8 -Value ('{0} Could not signal wallpaper host to close: {1}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss.fff'),$_.Exception.Message)
                }
            }
            exit 0
        } else {
            [System.Windows.Forms.MessageBox]::Show(("Removed: {0}`r`nFailed: {1}`r`n`r`n{2}" -f $removed,$failed.Count,($failed -join "`r`n")),'Neon Wallpaper','OK','Warning') | Out-Null
            exit 1
        }
    } catch {
        try { [System.Windows.Forms.MessageBox]::Show("Could not remove the scheduled task.`r`n`r`n$($_.Exception.Message)",'Neon Wallpaper','OK','Error') | Out-Null } catch {}
        exit 1
    }
}

function Write-Log([string]$Message) {
    try { Add-Content -LiteralPath $LogPath -Encoding UTF8 -Value ('{0} {1}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss.fff'), $Message) } catch {}
}

try {
    Add-Type -AssemblyName System.Windows.Forms, System.Drawing
    [System.Windows.Forms.Application]::EnableVisualStyles()

    if (-not ('NeonWallpaperMenuRenderer' -as [type])) {
        Add-Type -ReferencedAssemblies 'System.Windows.Forms.dll','System.Drawing.dll' -TypeDefinition @'
using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Windows.Forms;

public sealed class NeonWallpaperColorTable : ProfessionalColorTable {
    private readonly Color bg = Color.FromArgb(17, 24, 36);
    private readonly Color edge = Color.FromArgb(48, 67, 88);
    private readonly Color accent = Color.FromArgb(25, 190, 190);
    public override Color ToolStripDropDownBackground { get { return bg; } }
    public override Color MenuBorder { get { return edge; } }
    public override Color MenuItemBorder { get { return accent; } }
    public override Color MenuItemSelected { get { return Color.FromArgb(35, 58, 73); } }
    public override Color MenuItemSelectedGradientBegin { get { return Color.FromArgb(35, 58, 73); } }
    public override Color MenuItemSelectedGradientEnd { get { return Color.FromArgb(35, 58, 73); } }
    public override Color MenuItemPressedGradientBegin { get { return Color.FromArgb(27, 48, 64); } }
    public override Color MenuItemPressedGradientMiddle { get { return Color.FromArgb(27, 48, 64); } }
    public override Color MenuItemPressedGradientEnd { get { return Color.FromArgb(27, 48, 64); } }
    public override Color ImageMarginGradientBegin { get { return bg; } }
    public override Color ImageMarginGradientMiddle { get { return bg; } }
    public override Color ImageMarginGradientEnd { get { return bg; } }
    public override Color SeparatorDark { get { return Color.FromArgb(52, 69, 88); } }
    public override Color SeparatorLight { get { return bg; } }
}

public sealed class NeonWallpaperMenuRenderer : ToolStripProfessionalRenderer {
    public NeonWallpaperMenuRenderer() : base(new NeonWallpaperColorTable()) { RoundedEdges = true; }
    protected override void OnRenderToolStripBackground(ToolStripRenderEventArgs e) {
        using (SolidBrush b = new SolidBrush(Color.FromArgb(17, 24, 36))) e.Graphics.FillRectangle(b, e.AffectedBounds);
        using (Pen p = new Pen(Color.FromArgb(48, 67, 88))) {
            Rectangle r = e.AffectedBounds; r.Width -= 1; r.Height -= 1;
            e.Graphics.DrawRectangle(p, r);
        }
    }
    protected override void OnRenderMenuItemBackground(ToolStripItemRenderEventArgs e) {
        Rectangle r = new Rectangle(Point.Empty, e.Item.Size);
        if (e.Item.Selected && e.Item.Enabled) {
            r.Inflate(-3, -1);
            using (SolidBrush b = new SolidBrush(Color.FromArgb(35, 58, 73))) e.Graphics.FillRectangle(b, r);
            using (Pen p = new Pen(Color.FromArgb(25, 190, 190))) e.Graphics.DrawRectangle(p, r.X, r.Y, r.Width - 1, r.Height - 1);
        }
    }
    protected override void OnRenderSeparator(ToolStripSeparatorRenderEventArgs e) {
        int y = e.Item.Height / 2;
        using (Pen p = new Pen(Color.FromArgb(52, 69, 88)))
            e.Graphics.DrawLine(p, 12, y, e.Item.Width - 12, y);
    }
}
'@
    }

    if (-not ('NeonWallpaperNative' -as [type])) {
        Add-Type -TypeDefinition @'
using System;
using System.Text;
using System.Runtime.InteropServices;
public static class NeonWallpaperNative {
    public delegate bool EnumWindowsProc(IntPtr hwnd, IntPtr lParam);
    [StructLayout(LayoutKind.Sequential)] public struct RECT { public int Left, Top, Right, Bottom; }
    [DllImport("user32.dll", SetLastError=true)] [return: MarshalAs(UnmanagedType.Bool)] public static extern bool EnumWindows(EnumWindowsProc callback, IntPtr lParam);
    [DllImport("user32.dll", CharSet=CharSet.Unicode, SetLastError=true)] public static extern int GetClassName(IntPtr hwnd, StringBuilder name, int max);
    [DllImport("user32.dll", SetLastError=true)] public static extern IntPtr GetWindow(IntPtr hwnd, uint command);
    [DllImport("user32.dll", SetLastError=true)] [return: MarshalAs(UnmanagedType.Bool)] public static extern bool GetClientRect(IntPtr hwnd, out RECT rect);
    [DllImport("user32.dll", SetLastError=true)] public static extern IntPtr SetParent(IntPtr child, IntPtr parent);
    [DllImport("user32.dll", SetLastError=true)] public static extern IntPtr GetParent(IntPtr child);
    [DllImport("user32.dll", EntryPoint="GetWindowLongW", SetLastError=true)] public static extern int GetWindowLong(IntPtr hwnd, int index);
    [DllImport("user32.dll", EntryPoint="SetWindowLongW", SetLastError=true)] public static extern int SetWindowLong(IntPtr hwnd, int index, int value);
    [DllImport("user32.dll", SetLastError=true)] [return: MarshalAs(UnmanagedType.Bool)] public static extern bool SetLayeredWindowAttributes(IntPtr hwnd, uint colorKey, byte alpha, uint flags);
    [DllImport("user32.dll", SetLastError=true)] [return: MarshalAs(UnmanagedType.Bool)] public static extern bool SetWindowPos(IntPtr hwnd, IntPtr insertAfter, int x, int y, int cx, int cy, uint flags);
    [DllImport("user32.dll", SetLastError=true)] [return: MarshalAs(UnmanagedType.Bool)] public static extern bool ShowWindow(IntPtr hwnd, int command);
    [DllImport("user32.dll", SetLastError=true)] public static extern IntPtr GetForegroundWindow();

    public static IntPtr FindTopLevelByClass(string wanted) {
        IntPtr found = IntPtr.Zero;
        EnumWindows(delegate(IntPtr hwnd, IntPtr lp) {
            StringBuilder n = new StringBuilder(256); GetClassName(hwnd, n, n.Capacity);
            if (String.Equals(n.ToString(), wanted, StringComparison.Ordinal)) { found = hwnd; return false; }
            return true;
        }, IntPtr.Zero);
        return found;
    }
    public static IntPtr FindDirectChildByClass(IntPtr parent, string wanted) {
        const uint GW_CHILD=5, GW_HWNDNEXT=2;
        IntPtr h=GetWindow(parent,GW_CHILD);
        while(h!=IntPtr.Zero) { StringBuilder n=new StringBuilder(256); GetClassName(h,n,n.Capacity); if(String.Equals(n.ToString(),wanted,StringComparison.Ordinal)) return h; h=GetWindow(h,GW_HWNDNEXT); }
        return IntPtr.Zero;
    }
}
'@
    }

    $script:VideoPath = $null
    $script:MpvPath = 'C:\Program Files\MPV Player\mpv.exe'
    if (Test-Path -LiteralPath $SettingsPath) {
        try {
            $settings = Get-Content -LiteralPath $SettingsPath -Raw | ConvertFrom-Json
            if ($settings.VideoPath -and (Test-Path -LiteralPath ([string]$settings.VideoPath))) { $script:VideoPath = [string]$settings.VideoPath }
        } catch { Write-Log "Settings load warning: $_" }
    }

    function Save-Settings {
        try { [ordered]@{ VideoPath=$script:VideoPath } | ConvertTo-Json | Set-Content -LiteralPath $SettingsPath -Encoding UTF8 }
        catch { Write-Log "Settings save warning: $_" }
    }

    function Find-Mpv {
        $fixedPath = 'C:\Program Files\MPV Player\mpv.exe'
        if (Test-Path -LiteralPath $fixedPath -PathType Leaf) {
            $script:MpvPath = $fixedPath
            return $fixedPath
        }
        return $null
    }

    function Quote-Arg([string]$Value) { return '"' + $Value.Replace('"','\"') + '"' }

    $script:MpvProcess = $null
    $script:PipeName = $null
    $script:IsPaused = $false
    $script:HostHandle = [IntPtr]::Zero
    $script:ExplicitExit = $false

    function Stop-Mpv {
        if ($script:MpvProcess) {
            try {
                if (-not $script:MpvProcess.HasExited -and $script:PipeName) {
                    Send-MpvCommand '{"command":["quit"]}'
                    if (-not $script:MpvProcess.WaitForExit(1800)) { $script:MpvProcess.Kill(); [void]$script:MpvProcess.WaitForExit(1500) }
                }
            } catch { try { if (-not $script:MpvProcess.HasExited) { $script:MpvProcess.Kill() } } catch {} }
            try { $script:MpvProcess.Dispose() } catch {}
            $script:MpvProcess=$null
        }
        $script:PipeName=$null
        $script:IsPaused=$false
    }

    function Send-MpvCommand([string]$Json) {
        if (-not $script:PipeName) { return $false }
        $client = $null
        try {
            $client = New-Object System.IO.Pipes.NamedPipeClientStream('.', $script:PipeName, [System.IO.Pipes.PipeDirection]::Out, [System.IO.Pipes.PipeOptions]::None)
            $client.Connect(350)
            $bytes = [Text.Encoding]::UTF8.GetBytes($Json + "`n")
            $client.Write($bytes,0,$bytes.Length); $client.Flush()
            return $true
        } catch { Write-Log "MPV IPC command failed: $_"; return $false }
        finally { if ($client) { $client.Dispose() } }
    }

    function Start-Mpv([string]$Path) {
        if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { return }
        if ([IO.Path]::GetExtension($Path) -ine '.mp4') {
            [System.Windows.Forms.MessageBox]::Show('Please select an MP4 file.',$AppName,'OK','Information') | Out-Null; return
        }
        $mpv = Find-Mpv
        if (-not $mpv -or -not (Test-Path -LiteralPath $mpv)) {
            [System.Windows.Forms.MessageBox]::Show("MPV was not found at the configured installation path.`r`n`r`nhttps://mpv.io/installation/",$AppName,'OK','Warning') | Out-Null
            return
        }
        Stop-Mpv
        $script:VideoPath = (Resolve-Path -LiteralPath $Path).Path
        Save-Settings
        $script:PipeName = 'NeonWallpaper-' + [Guid]::NewGuid().ToString('N')
        $hwndNumber = $script:HostHandle.ToInt64().ToString()
        $args = @(
            "--wid=$hwndNumber", '--no-border', '--no-osc', '--no-osd-bar', '--no-input-default-bindings',
            '--force-window=yes', '--keep-open=no', '--loop-file=inf', '--hwdec=auto-safe',
            '--vo=gpu', '--gpu-api=d3d11', "--input-ipc-server=\\.\pipe\$($script:PipeName)",
            '--log-file=' + (Join-Path $AppDir 'mpv.log'), $script:VideoPath
        )
        $start = New-Object System.Diagnostics.ProcessStartInfo
        $start.FileName = $mpv
        $start.WorkingDirectory = Split-Path -Parent $mpv
        $start.Arguments = (($args | ForEach-Object { Quote-Arg ([string]$_) }) -join ' ')
        $start.UseShellExecute = $false
        $start.CreateNoWindow = $true
        try {
            $script:MpvProcess = [System.Diagnostics.Process]::Start($start)
            $script:IsPaused = $false
            Write-Log "Started MPV. PID=$($script:MpvProcess.Id); HWND=$hwndNumber; video=$script:VideoPath"
            Set-TrayTooltip ('Neon Wallpaper - ' + [IO.Path]::GetFileName($script:VideoPath))
        } catch {
            Write-Log "MPV start failed: $_"
            [System.Windows.Forms.MessageBox]::Show("Could not start MPV.`r`n$($_.Exception.Message)",$AppName,'OK','Error') | Out-Null
        }
    }

    function Set-TrayTooltip([string]$Text) {
        # NotifyIcon.Text is limited to 63 characters in Windows Forms.
        if ([string]::IsNullOrWhiteSpace($Text)) { $Text = $AppName }
        if ($Text.Length -gt 63) { $Text = $Text.Substring(0,60) + '...' }
        $tray.Text = $Text
    }

    function Choose-Video {
        $dialog = New-Object System.Windows.Forms.OpenFileDialog
        $dialog.Title='Choose an MP4 wallpaper'; $dialog.Filter='MP4 video (*.mp4)|*.mp4'; $dialog.CheckFileExists=$true
        if ($dialog.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) { Start-Mpv $dialog.FileName }
        $dialog.Dispose()
    }

    # Desktop host window: a real Win32 child of Progman, layered and placed
    # directly below SHELLDLL_DefView and above the wallpaper WorkerW.
    $form = New-Object System.Windows.Forms.Form
    $form.Text = 'Neon Wallpaper Host'
    $form.FormBorderStyle = [System.Windows.Forms.FormBorderStyle]::None
    $form.ShowInTaskbar = $false
    $form.StartPosition = [System.Windows.Forms.FormStartPosition]::Manual
    $form.BackColor = [System.Drawing.Color]::Black
    $form.TopMost = $false
    $form.Width = 800; $form.Height = 600
    $form.Add_Load({
        try {
            # Explorer can rebuild the desktop window tree during sign-in or shell refresh.
            # Retry Progman/DefView discovery; WorkerW is optional in the raised-desktop path.
            $progman = [IntPtr]::Zero
            $iconView = [IntPtr]::Zero
            $worker = [IntPtr]::Zero
            for ($attempt = 1; $attempt -le 15; $attempt++) {
                $progman = [NeonWallpaperNative]::FindTopLevelByClass('Progman')
                if ($progman -ne [IntPtr]::Zero) {
                    $iconView = [NeonWallpaperNative]::FindDirectChildByClass($progman,'SHELLDLL_DefView')
                    if ($iconView -ne [IntPtr]::Zero) {
                        $worker = [NeonWallpaperNative]::FindDirectChildByClass($progman,'WorkerW')
                        break
                    }
                }
                Write-Log ("Desktop shell not ready (attempt {0}/15); retrying in 500 ms." -f $attempt)
                Start-Sleep -Milliseconds 500
            }
            if ($progman -eq [IntPtr]::Zero) { throw 'Could not locate the Progman desktop window after 15 attempts.' }
            if ($iconView -eq [IntPtr]::Zero) { throw 'Could not locate SHELLDLL_DefView after waiting for the desktop shell.' }
            if ($worker -eq [IntPtr]::Zero) {
                Write-Log 'No direct-child WorkerW found under Progman; continuing with the raised-desktop child-host arrangement without WorkerW reordering.'
            }
            $progStyle = [NeonWallpaperNative]::GetWindowLong($progman,-20)
            $raised = (($progStyle -band 0x00200000) -ne 0)
            if (-not $raised) { throw ('This build is not reporting the raised desktop (Progman ex-style 0x{0:X8}). This build is configured specifically for the raised-desktop Lively approach; no fallback parenting was attempted.' -f $progStyle) }

            $host = $form.Handle
            $script:HostHandle = $host
            $rect = New-Object NeonWallpaperNative+RECT
            if (-not [NeonWallpaperNative]::GetClientRect($progman,[ref]$rect)) { throw 'GetClientRect(Progman) failed.' }
            $w = [Math]::Max(1,$rect.Right-$rect.Left); $h = [Math]::Max(1,$rect.Bottom-$rect.Top)
            $form.Width=$w; $form.Height=$h; $form.Left=0; $form.Top=0

            # Convert Form HWND into an opaque, non-activating layered child.
            $GWL_STYLE=-16; $GWL_EXSTYLE=-20
            $WS_CHILD=0x40000000; $WS_POPUP=-2147483648; $WS_VISIBLE=0x10000000
            $WS_EX_LAYERED=0x00080000; $WS_EX_NOACTIVATE=0x08000000; $WS_EX_TOOLWINDOW=0x00000080
            $style = [NeonWallpaperNative]::GetWindowLong($host,$GWL_STYLE)
            $style = ($style -band (-bnot $WS_POPUP)) -bor $WS_CHILD -bor $WS_VISIBLE
            [void][NeonWallpaperNative]::SetWindowLong($host,$GWL_STYLE,$style)
            $ex = [NeonWallpaperNative]::GetWindowLong($host,$GWL_EXSTYLE)
            $ex = $ex -bor $WS_EX_LAYERED -bor $WS_EX_NOACTIVATE -bor $WS_EX_TOOLWINDOW
            [void][NeonWallpaperNative]::SetWindowLong($host,$GWL_EXSTYLE,$ex)
            [void][NeonWallpaperNative]::SetParent($host,$progman)
            if ([NeonWallpaperNative]::GetParent($host) -ne $progman) { throw 'SetParent verification failed: host is not a child of Progman.' }
            if (-not [NeonWallpaperNative]::SetLayeredWindowAttributes($host,0,255,2)) { throw 'SetLayeredWindowAttributes(alpha=255) failed.' }
            # Insert host immediately after the icon view in child Z-order.
            $SWP_NOSIZE=0x0001; $SWP_NOMOVE=0x0002; $SWP_NOACTIVATE=0x0010; $SWP_FRAMECHANGED=0x0020; $SWP_SHOWWINDOW=0x0040
            if (-not [NeonWallpaperNative]::SetWindowPos($host,$iconView,0,0,$w,$h,$SWP_NOACTIVATE -bor $SWP_FRAMECHANGED -bor $SWP_SHOWWINDOW)) { throw 'SetWindowPos(host below SHELLDLL_DefView) failed.' }
            # If this Explorer layout exposes a direct-child WorkerW, keep it behind
            # the live renderer. Do not fail initialization when that optional window is absent.
            if ($worker -ne [IntPtr]::Zero) {
                if (-not [NeonWallpaperNative]::SetWindowPos($worker,$host,0,0,0,0,$SWP_NOSIZE -bor $SWP_NOMOVE -bor $SWP_NOACTIVATE)) {
                    Write-Log 'WorkerW was found but could not be reordered; continuing because the raised-desktop host is already positioned below SHELLDLL_DefView.'
                }
            }
            [void][NeonWallpaperNative]::ShowWindow($host,8) # SW_SHOWNA
            $workerText = if ($worker -eq [IntPtr]::Zero) { 'none (optional)' } else { '0x{0:X}' -f $worker.ToInt64() }
            Write-Log ('Raised desktop host ready. Progman=0x{0:X}; DefView=0x{1:X}; WorkerW={2}; Host=0x{3:X}; exStyle=0x{4:X8}; size={5}x{6}' -f $progman.ToInt64(),$iconView.ToInt64(),$workerText,$host.ToInt64(),$progStyle,$w,$h)
            if ($script:VideoPath) { Start-Mpv $script:VideoPath } else { Choose-Video }
        } catch {
            Write-Log "Desktop host initialization failed: $_"
            [System.Windows.Forms.MessageBox]::Show("Could not initialize the Lively-style desktop host.`r`n`r`n$($_.Exception.Message)`r`n`r`nSee log: $LogPath",$AppName,'OK','Error') | Out-Null
            $form.Close()
        }
    }.GetNewClosure())

    # Tray UI — custom neon glyph + dark, restrained menu styling.
    function New-NeonTrayIcon {
        $bmp = New-Object System.Drawing.Bitmap 64,64,([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
        $g = [System.Drawing.Graphics]::FromImage($bmp)
        $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
        $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
        $g.Clear([System.Drawing.Color]::Transparent)

        $outer = New-Object System.Drawing.Rectangle 3,3,58,58
        $bgBrush = New-Object System.Drawing.Drawing2D.LinearGradientBrush($outer, [System.Drawing.Color]::FromArgb(24,34,52), [System.Drawing.Color]::FromArgb(9,15,25), 45)
        $path = New-Object System.Drawing.Drawing2D.GraphicsPath
        $d=14; $path.AddArc(3,3,$d,$d,180,90); $path.AddArc(47,3,$d,$d,270,90); $path.AddArc(47,47,$d,$d,0,90); $path.AddArc(3,47,$d,$d,90,90); $path.CloseFigure()
        $g.FillPath($bgBrush,$path)
        $glow = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(90,20,220,205),3)
        $edge = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(255,80,235,220),2)
        $g.DrawPath($glow,$path); $g.DrawPath($edge,$path)

        # Monitor frame and stand.
        $screenPath = New-Object System.Drawing.Drawing2D.GraphicsPath
        $screenPath.AddArc(12,13,6,6,180,90); $screenPath.AddArc(46,13,6,6,270,90); $screenPath.AddArc(46,39,6,6,0,90); $screenPath.AddArc(12,39,6,6,90,90); $screenPath.CloseFigure()
        $screenBrush = New-Object System.Drawing.Drawing2D.LinearGradientBrush((New-Object System.Drawing.Rectangle 14,14,36,28),[System.Drawing.Color]::FromArgb(34,67,91),[System.Drawing.Color]::FromArgb(12,27,43),90)
        $g.FillPath($screenBrush,$screenPath)
        $screenPen = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(255,125,245,231),2)
        $g.DrawPath($screenPen,$screenPath)
        $play = New-Object System.Drawing.Drawing2D.GraphicsPath
        $play.AddPolygon([System.Drawing.Point[]]@([System.Drawing.Point]::new(27,20),[System.Drawing.Point]::new(27,36),[System.Drawing.Point]::new(40,28)))
        $playBrush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255,105,250,220))
        $g.FillPath($playBrush,$play)
        $standPen = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(255,125,245,231),2.4)
        $g.DrawLine($standPen,32,42,32,47); $g.DrawLine($standPen,24,49,40,49)

        $hIcon = $bmp.GetHicon()
        $icon = [System.Drawing.Icon]::FromHandle($hIcon).Clone()
        $g.Dispose(); $bmp.Dispose(); $bgBrush.Dispose(); $path.Dispose(); $glow.Dispose(); $edge.Dispose(); $screenPath.Dispose(); $screenBrush.Dispose(); $screenPen.Dispose(); $play.Dispose(); $playBrush.Dispose(); $standPen.Dispose()
        return $icon
    }

    if (-not ('NeonWallpaperNativeMenu' -as [type])) {
        Add-Type -ReferencedAssemblies 'System.Windows.Forms.dll' -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class NeonWallpaperNativeMenu {
    [DllImport("user32.dll", SetLastError=true)] public static extern IntPtr CreatePopupMenu();
    [DllImport("user32.dll", EntryPoint="AppendMenuW", CharSet=CharSet.Unicode, SetLastError=true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    private static extern bool AppendMenuNative(IntPtr menu, uint flags, UIntPtr id, string text);

    // PowerShell 5.1 cannot reliably cast an Int32 literal directly to UIntPtr.
    // Accept UInt64 at the PowerShell boundary and construct the native pointer-sized ID here.
    public static bool AppendMenu(IntPtr menu, uint flags, ulong id, string text) {
        return AppendMenuNative(menu, flags, new UIntPtr(id), text);
    }
    [DllImport("user32.dll", SetLastError=true)] [return: MarshalAs(UnmanagedType.Bool)] public static extern bool DestroyMenu(IntPtr menu);
    [DllImport("user32.dll", SetLastError=true)] public static extern uint TrackPopupMenuEx(IntPtr menu, uint flags, int x, int y, IntPtr hwnd, IntPtr parameters);
    [DllImport("user32.dll", SetLastError=true)] [return: MarshalAs(UnmanagedType.Bool)] public static extern bool SetForegroundWindow(IntPtr hwnd);
    [DllImport("user32.dll", SetLastError=true)] [return: MarshalAs(UnmanagedType.Bool)] public static extern bool PostMessage(IntPtr hwnd, uint message, IntPtr wParam, IntPtr lParam);
}
'@
    }

    $tray = New-Object System.Windows.Forms.NotifyIcon
    $tray.Icon = New-NeonTrayIcon
    $tray.Text = 'Neon Wallpaper'

    function Remove-WallpaperScheduledTask {
        try {
            # Request elevation immediately. Windows displays the UAC prompt;
            # the elevated process performs the task lookup and deletion.
            $powershell = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
            $scriptArgument = '"' + $PSCommandPath + '"'
            $hostHandleHex = $form.Handle.ToInt64().ToString('X')
            $arguments = '-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File ' + $scriptArgument + ' -RemoveScheduledTask -CloseWindowHandle ' + $hostHandleHex
            Start-Process -FilePath $powershell -ArgumentList $arguments -Verb RunAs -WindowStyle Hidden -ErrorAction Stop | Out-Null
            Write-Log 'Launched elevated scheduled-task removal.'
        } catch {
            if ($_.Exception.Message -match '(?i)cancell?ed by the user|operation was cancelled') {
                Write-Log 'User cancelled the UAC elevation prompt.'
                return
            }
            Write-Log "Could not launch elevated task removal: $_"
            [System.Windows.Forms.MessageBox]::Show(
                "Could not start the task-removal operation.`r`n`r`n$($_.Exception.Message)",
                $AppName,'OK','Error'
            ) | Out-Null
        }
    }

    # Use a real Win32 HMENU instead of WinForms ContextMenuStrip. Explorer-style
    # menu dismissal is handled by TrackPopupMenuEx when the user clicks elsewhere.
    function Show-NeonWallpaperTrayMenu {
        $nativeMenu = [NeonWallpaperNativeMenu]::CreatePopupMenu()
        if ($nativeMenu -eq [IntPtr]::Zero) { Write-Log 'CreatePopupMenu failed.'; return }
        try {
            $MF_STRING = [uint32]0x00000000
            $MF_GRAYED = [uint32]0x00000001
            $MF_SEPARATOR = [uint32]0x00000800
            [void][NeonWallpaperNativeMenu]::AppendMenu($nativeMenu,$MF_STRING,1,'Change wallpaper...')
            $pauseText = if ($script:IsPaused) { 'Resume playback' } else { 'Pause playback' }
            $pauseFlags = if (-not $script:MpvProcess -or $script:MpvProcess.HasExited) { $MF_GRAYED } else { $MF_STRING }
            [void][NeonWallpaperNativeMenu]::AppendMenu($nativeMenu,$pauseFlags,2,$pauseText)
            $playingText = if ($script:VideoPath) { 'Playing: ' + [IO.Path]::GetFileName($script:VideoPath) } else { 'No video selected' }
            [void][NeonWallpaperNativeMenu]::AppendMenu($nativeMenu,($MF_STRING -bor $MF_GRAYED),3,$playingText)
            [void][NeonWallpaperNativeMenu]::AppendMenu($nativeMenu,$MF_SEPARATOR,0,$null)
            [void][NeonWallpaperNativeMenu]::AppendMenu($nativeMenu,$MF_STRING,4,'Open log file')
            [void][NeonWallpaperNativeMenu]::AppendMenu($nativeMenu,$MF_STRING,5,'Remove task')
            [void][NeonWallpaperNativeMenu]::AppendMenu($nativeMenu,$MF_SEPARATOR,0,$null)
            [void][NeonWallpaperNativeMenu]::AppendMenu($nativeMenu,$MF_STRING,6,'Exit Neon Wallpaper')

            $point = [System.Windows.Forms.Cursor]::Position
            [void][NeonWallpaperNativeMenu]::SetForegroundWindow($form.Handle)
            # TPM_RIGHTBUTTON | TPM_RETURNCMD | TPM_NONOTIFY
            $command = [NeonWallpaperNativeMenu]::TrackPopupMenuEx($nativeMenu,0x0188,$point.X,$point.Y,$form.Handle,[IntPtr]::Zero)
            [void][NeonWallpaperNativeMenu]::PostMessage($form.Handle,0x0000,[IntPtr]::Zero,[IntPtr]::Zero) # WM_NULL

            switch ([int]$command) {
                1 { Choose-Video }
                2 {
                    if ($script:MpvProcess -and -not $script:MpvProcess.HasExited) {
                        $next = -not $script:IsPaused
                        if (Send-MpvCommand ('{"command":["set_property","pause",' + $next.ToString().ToLowerInvariant() + ']}')) {
                            $script:IsPaused=$next
                        }
                    }
                }
                4 { if (Test-Path -LiteralPath $LogPath) { Start-Process -FilePath $LogPath } else { Write-Log 'Log opened on request.'; Start-Process -FilePath $LogPath } }
                5 { Remove-WallpaperScheduledTask }
                6 { $script:ExplicitExit=$true; $form.Close() }
            }
        } finally {
            [void][NeonWallpaperNativeMenu]::DestroyMenu($nativeMenu)
        }
    }

    # Both mouse buttons open the native menu; TrackPopupMenuEx owns its lifetime
    # and dismisses it automatically on outside click or Escape.
    $tray.Add_MouseUp({
        param($sender, $e)
        if ($e.Button -eq [System.Windows.Forms.MouseButtons]::Left -or
            $e.Button -eq [System.Windows.Forms.MouseButtons]::Right) {
            Show-NeonWallpaperTrayMenu
        }
    }.GetNewClosure())

    $tray.Visible = $true
    if ($script:VideoPath) { Set-TrayTooltip ('Neon Wallpaper - ' + [IO.Path]::GetFileName($script:VideoPath)) }

    $form.Add_FormClosing({
        Stop-Mpv
        try { $tray.Visible=$false; $tray.Dispose(); if ($tray.Icon) { $tray.Icon.Dispose() } } catch {}
        Write-Log 'Application closed.'
    })

    Write-Log 'Starting Neon Wallpaper using MPV and raised-desktop layered-child hosting.'
    [System.Windows.Forms.Application]::Run($form)
}
catch {
    Write-Log ("FATAL: " + ($_ | Out-String))
    try { [System.Windows.Forms.MessageBox]::Show("Neon Wallpaper failed to start.`r`n`r`n$($_.Exception.Message)`r`n`r`nLog: $LogPath",'Neon Wallpaper','OK','Error') | Out-Null } catch {}
}
