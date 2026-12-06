# Neon Wallpaper - MPV renderer using the Windows 11 raised-desktop layered-child approach.
# Windows PowerShell 5.1. MPV (mpv.exe + its adjacent DLLs) is required.
# The Neon Clock script is not modified or managed by this program.

$ErrorActionPreference = 'Stop'
$AppName = 'Neon Wallpaper'
$AppDir = Join-Path $env:APPDATA 'Neon-Wallpaper'
$SettingsPath = Join-Path $AppDir 'settings.json'
$LogPath = Join-Path $AppDir 'Neon-Wallpaper.log'
New-Item -ItemType Directory -Path $AppDir -Force | Out-Null

function Write-Log([string]$Message) {
    try { Add-Content -LiteralPath $LogPath -Encoding UTF8 -Value ('{0} {1}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss.fff'), $Message) } catch {}
}

try {
    Add-Type -AssemblyName System.Windows.Forms, System.Drawing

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
        if ($script:PauseItem) { $script:PauseItem.Text='Pause playback' }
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
            $script:PauseItem.Text = 'Pause'
            Write-Log "Started MPV. PID=$($script:MpvProcess.Id); HWND=$hwndNumber; video=$script:VideoPath"
            $script:VideoItem.Text = 'Playing: ' + [IO.Path]::GetFileName($script:VideoPath)
            Set-TrayTooltip ('Neon Wallpaper — ' + [IO.Path]::GetFileName($script:VideoPath))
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
            $progman = [NeonWallpaperNative]::FindTopLevelByClass('Progman')
            if ($progman -eq [IntPtr]::Zero) { throw 'Could not locate Progman.' }
            $iconView = [NeonWallpaperNative]::FindDirectChildByClass($progman,'SHELLDLL_DefView')
            if ($iconView -eq [IntPtr]::Zero) { throw 'Could not locate SHELLDLL_DefView under Progman.' }
            $worker = [NeonWallpaperNative]::FindDirectChildByClass($progman,'WorkerW')
            if ($worker -eq [IntPtr]::Zero) { throw 'Could not locate the wallpaper WorkerW under Progman.' }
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
            # Keep the static wallpaper WorkerW immediately behind the live renderer.
            if (-not [NeonWallpaperNative]::SetWindowPos($worker,$host,0,0,0,0,$SWP_NOSIZE -bor $SWP_NOMOVE -bor $SWP_NOACTIVATE)) { throw 'SetWindowPos(WorkerW behind renderer) failed.' }
            [void][NeonWallpaperNative]::ShowWindow($host,8) # SW_SHOWNA
            Write-Log ('Raised desktop host ready. Progman=0x{0:X}; DefView=0x{1:X}; WorkerW=0x{2:X}; Host=0x{3:X}; exStyle=0x{4:X8}; size={5}x{6}' -f $progman.ToInt64(),$iconView.ToInt64(),$worker.ToInt64(),$host.ToInt64(),$progStyle,$w,$h)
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

    $tray = New-Object System.Windows.Forms.NotifyIcon
    $tray.Icon = New-NeonTrayIcon
    $tray.Text = 'Neon Wallpaper'

    # Use the native Win32 tray menu instead of a custom-drawn ToolStrip.
    # This follows the light Windows menu appearance shown in the reference.
    $menu = New-Object System.Windows.Forms.ContextMenu

    $chooseItem = New-Object System.Windows.Forms.MenuItem('Change wallpaper…')
    [void]$menu.MenuItems.Add($chooseItem)

    $script:PauseItem = New-Object System.Windows.Forms.MenuItem('Pause playback')
    [void]$menu.MenuItems.Add($script:PauseItem)

    $script:VideoItem = New-Object System.Windows.Forms.MenuItem('No video selected')
    $script:VideoItem.Enabled = $false
    [void]$menu.MenuItems.Add($script:VideoItem)

    [void]$menu.MenuItems.Add((New-Object System.Windows.Forms.MenuItem('-')))

    $openLogItem = New-Object System.Windows.Forms.MenuItem('Open log file')
    [void]$menu.MenuItems.Add($openLogItem)

    [void]$menu.MenuItems.Add((New-Object System.Windows.Forms.MenuItem('-')))

    $exitItem = New-Object System.Windows.Forms.MenuItem('Exit Neon Wallpaper')
    [void]$menu.MenuItems.Add($exitItem)

    $tray.ContextMenu = $menu
    $tray.Add_MouseUp({
        param($sender, $e)
        if ($e.Button -eq [System.Windows.Forms.MouseButtons]::Left) {
            $screenPoint = [System.Windows.Forms.Cursor]::Position
            $clientPoint = $form.PointToClient($screenPoint)
            $menu.Show($form, $clientPoint)
        }
    })
    $tray.Visible = $true
    if ($script:VideoPath) { $script:VideoItem.Text = 'Playing: ' + [IO.Path]::GetFileName($script:VideoPath); Set-TrayTooltip ('Neon Wallpaper — ' + [IO.Path]::GetFileName($script:VideoPath)) }

    $chooseItem.Add_Click({ Choose-Video })
    $script:PauseItem.Add_Click({
        if (-not $script:MpvProcess -or $script:MpvProcess.HasExited) { return }
        $next = -not $script:IsPaused
        if (Send-MpvCommand ('{"command":["set_property","pause",' + $next.ToString().ToLowerInvariant() + ']}')) {
            $script:IsPaused=$next; $script:PauseItem.Text=if($next){'Resume playback'}else{'Pause playback'}
        }
    })
    $openLogItem.Add_Click({ if (Test-Path -LiteralPath $LogPath) { Start-Process -FilePath $LogPath } else { Write-Log 'Log opened on request.'; Start-Process -FilePath $LogPath } })
    $exitItem.Add_Click({ $script:ExplicitExit=$true; $form.Close() })

    $form.Add_FormClosing({
        Stop-Mpv
        try { $tray.Visible=$false; $tray.Dispose(); if ($tray.Icon) { $tray.Icon.Dispose() }; $menu.Dispose() } catch {}
        Write-Log 'Application closed.'
    })

    Write-Log 'Starting Neon Wallpaper using MPV and raised-desktop layered-child hosting.'
    [System.Windows.Forms.Application]::Run($form)
}
catch {
    Write-Log ("FATAL: " + ($_ | Out-String))
    try { [System.Windows.Forms.MessageBox]::Show("Neon Wallpaper failed to start.`r`n`r`n$($_.Exception.Message)`r`n`r`nLog: $LogPath",'Neon Wallpaper','OK','Error') | Out-Null } catch {}
}
