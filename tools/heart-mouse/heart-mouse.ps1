# Heart mouse trail for Windows 10/11 (Windows PowerShell 5.1 + WPF).
# Hearts scatter along the path of the mouse pointer, on the whole desktop.
# This file is ASCII-only on purpose, so it runs the same under any code page.

$created = $false
$mutex = New-Object System.Threading.Mutex($true, 'CareerCatcherHeartMouse', [ref]$created)
if (-not $created) { exit }   # already running

# ---- settings you can change -------------------------------------------
$script:Colors      = @('#FF4D6D', '#FF758F', '#FF8FA3', '#FFB3C1', '#F72585', '#FF99C8')
$script:MinSize     = 14      # smallest heart (px)
$script:MaxSize     = 30      # largest heart (px)
$script:SpawnEvery  = 18      # a new heart every N px of mouse travel
$script:MaxHearts   = 90      # upper limit of hearts on screen
$script:MinLife     = 0.8     # seconds
$script:MaxLife     = 1.5     # seconds
# -------------------------------------------------------------------------

try {
    Add-Type -AssemblyName PresentationFramework
    Add-Type -AssemblyName PresentationCore
    Add-Type -AssemblyName WindowsBase
    Add-Type -AssemblyName System.Windows.Forms
    Add-Type -AssemblyName System.Drawing

    Add-Type @"
using System;
using System.Runtime.InteropServices;
public static class HeartNative {
    [StructLayout(LayoutKind.Sequential)] public struct POINT { public int X; public int Y; }
    [DllImport("user32.dll")] public static extern bool GetCursorPos(out POINT p);
    [DllImport("user32.dll")] public static extern int GetWindowLong(IntPtr h, int i);
    [DllImport("user32.dll")] public static extern int SetWindowLong(IntPtr h, int i, int v);
}
"@

    # Korean UI text built from code points (keeps this file ASCII)
    $txtTitle = -join [char[]](0xD558, 0xD2B8, 0x20, 0xB9C8, 0xC6B0, 0xC2A4)   # "heart mouse"
    $txtOff   = -join [char[]](0xB044, 0xAE30)                                 # "turn off"
    $script:HeartChar = [string][char]0x2665

    $script:rand   = New-Object System.Random
    $script:hearts = New-Object System.Collections.ArrayList
    $script:font   = New-Object System.Windows.Media.FontFamily('Segoe UI Symbol')
    $conv = New-Object System.Windows.Media.BrushConverter
    $script:brushes = @($script:Colors | ForEach-Object { $b = $conv.ConvertFromString($_); $b.Freeze(); $b })

    # ---- transparent, click-through window over all monitors ----
    $script:win = New-Object System.Windows.Window
    $script:win.Title              = $txtTitle
    $script:win.WindowStyle        = 'None'
    $script:win.ResizeMode         = 'NoResize'
    $script:win.AllowsTransparency = $true
    $script:win.Background         = [System.Windows.Media.Brushes]::Transparent
    $script:win.Topmost            = $true
    $script:win.ShowInTaskbar      = $false
    $script:win.ShowActivated      = $false
    $script:win.Focusable          = $false
    $script:win.IsHitTestVisible   = $false
    $script:win.Left   = [System.Windows.SystemParameters]::VirtualScreenLeft
    $script:win.Top    = [System.Windows.SystemParameters]::VirtualScreenTop
    $script:win.Width  = [System.Windows.SystemParameters]::VirtualScreenWidth
    $script:win.Height = [System.Windows.SystemParameters]::VirtualScreenHeight

    $script:canvas = New-Object System.Windows.Controls.Canvas
    $script:canvas.IsHitTestVisible = $false
    $script:win.Content = $script:canvas
    $script:win.Show()

    # WS_EX_TRANSPARENT (clicks pass through) + WS_EX_TOOLWINDOW (no Alt-Tab) + WS_EX_NOACTIVATE
    $hwnd = (New-Object System.Windows.Interop.WindowInteropHelper($script:win)).Handle
    $ex = [HeartNative]::GetWindowLong($hwnd, -20)
    [void][HeartNative]::SetWindowLong($hwnd, -20, ($ex -bor 0x20 -bor 0x80 -bor 0x08000000))

    # ---- tray icon with a "turn off" menu ----
    $bmp = New-Object System.Drawing.Bitmap(32, 32)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $pink = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 255, 77, 109))
    $g.FillEllipse($pink, 2, 4, 15, 15)
    $g.FillEllipse($pink, 15, 4, 15, 15)
    $tri = [System.Drawing.Point[]]@(
        (New-Object System.Drawing.Point(3, 15)),
        (New-Object System.Drawing.Point(29, 15)),
        (New-Object System.Drawing.Point(16, 30)))
    $g.FillPolygon($pink, $tri)
    $g.Dispose()

    $script:tray = New-Object System.Windows.Forms.NotifyIcon
    $script:tray.Icon = [System.Drawing.Icon]::FromHandle($bmp.GetHicon())
    $script:tray.Text = $txtTitle
    $menu = New-Object System.Windows.Forms.ContextMenuStrip
    $item = $menu.Items.Add($txtOff)
    $item.Add_Click({ $script:tray.Visible = $false; $script:win.Close() })
    $script:tray.ContextMenuStrip = $menu
    $script:tray.Visible = $true

    # ---- animation ----
    $script:lastX = -9999
    $script:lastY = -9999
    $script:clock = [System.Diagnostics.Stopwatch]::StartNew()
    $script:prev  = 0.0

    $timer = New-Object System.Windows.Threading.DispatcherTimer
    $timer.Interval = [TimeSpan]::FromMilliseconds(16)
    $timer.Add_Tick({
        try {
            $now = $script:clock.Elapsed.TotalSeconds
            $dt  = $now - $script:prev
            $script:prev = $now
            if ($dt -gt 0.1) { $dt = 0.1 }

            $p = New-Object 'HeartNative+POINT'
            [void][HeartNative]::GetCursorPos([ref]$p)
            $dx = $p.X - $script:lastX
            $dy = $p.Y - $script:lastY
            $moved = ($dx * $dx + $dy * $dy) -ge ($script:SpawnEvery * $script:SpawnEvery)

            if ($moved) {
                $first = ($script:lastX -eq -9999)
                $script:lastX = $p.X
                $script:lastY = $p.Y
                if (-not $first -and $script:hearts.Count -lt $script:MaxHearts) {
                    $pt = $script:win.PointFromScreen((New-Object System.Windows.Point([double]$p.X, [double]$p.Y)))
                    $size = $script:rand.Next($script:MinSize, $script:MaxSize + 1)

                    $tb = New-Object System.Windows.Controls.TextBlock
                    $tb.Text = $script:HeartChar
                    $tb.FontFamily = $script:font
                    $tb.FontSize = $size
                    $tb.Foreground = $script:brushes[$script:rand.Next($script:brushes.Count)]
                    $tb.IsHitTestVisible = $false
                    $tb.RenderTransformOrigin = New-Object System.Windows.Point(0.5, 0.5)
                    $tb.RenderTransform = New-Object System.Windows.Media.RotateTransform(($script:rand.NextDouble() * 50 - 25))
                    [void]$script:canvas.Children.Add($tb)

                    $h = @{
                        tb   = $tb
                        x    = $pt.X - $size * 0.4 + ($script:rand.NextDouble() * 12 - 6)
                        y    = $pt.Y - $size * 0.6 + ($script:rand.NextDouble() * 12 - 6)
                        vx   = $script:rand.NextDouble() * 70 - 35
                        vy   = -30 - $script:rand.NextDouble() * 60
                        sway = $script:rand.NextDouble() * 6.28
                        born = $now
                        life = $script:MinLife + $script:rand.NextDouble() * ($script:MaxLife - $script:MinLife)
                    }
                    [void]$script:hearts.Add($h)
                }
            }

            for ($i = $script:hearts.Count - 1; $i -ge 0; $i--) {
                $h = $script:hearts[$i]
                $t = ($now - $h.born) / $h.life
                if ($t -ge 1) {
                    $script:canvas.Children.Remove($h.tb)
                    $script:hearts.RemoveAt($i)
                    continue
                }
                $h.x += ($h.vx + [Math]::Sin($now * 4 + $h.sway) * 25) * $dt
                $h.y += $h.vy * $dt
                [System.Windows.Controls.Canvas]::SetLeft($h.tb, $h.x)
                [System.Windows.Controls.Canvas]::SetTop($h.tb, $h.y)
                $h.tb.Opacity = 1 - $t * $t
            }
        } catch { }
    })

    $script:win.Add_Closed({
        [System.Windows.Threading.Dispatcher]::CurrentDispatcher.InvokeShutdown()
    })

    $timer.Start()
    [System.Windows.Threading.Dispatcher]::Run()
    $timer.Stop()
}
catch {
    try {
        Add-Type -AssemblyName System.Windows.Forms
        [void][System.Windows.Forms.MessageBox]::Show("Heart mouse could not start:`n" + $_.Exception.Message, 'heart-mouse')
    } catch { }
}
finally {
    if ($script:tray) { $script:tray.Visible = $false; $script:tray.Dispose() }
    try { $mutex.ReleaseMutex() } catch { }
}
