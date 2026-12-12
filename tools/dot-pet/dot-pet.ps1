# Dot pet for Windows 10/11 (Windows PowerShell 5.1 + WPF).
# A small pixel character that walks along the bottom of the desktop.
# This file is ASCII-only on purpose, so it runs the same under any code page.

$created = $false
$mutex = New-Object System.Threading.Mutex($true, 'CareerCatcherDotPet', [ref]$created)
if (-not $created) { exit }   # already running

# ---- settings you can change -------------------------------------------
$script:Pixel     = 5          # size of one dot (px). 4 = small, 5 = normal, 7 = big
$script:BodyColor = '#35B89A'  # body
$script:EyeColor  = '#26323A'  # eyes
$script:ShineColor = '#FFFFFF' # eye highlight
$script:CheekColor = '#FF9DB5' # cheeks
$script:WalkSpeed = 60         # walking speed (px per second)
$script:JumpPower = 430        # jump strength
$script:TalkSeconds = 2.5      # how long a speech bubble stays
# -------------------------------------------------------------------------

# ---- the character, drawn with letters ----------------------------------
# . = empty, B = body, D = eye, W = eye highlight, P = cheek   (16 x 14 dots)
$sprIdle = @(
    '....BB.......BB.',
    '....BBB.....BBB.',
    '....BBBBBBBBBBB.',
    '...BBBBBBBBBBBBB',
    '...BBBBBBBBBBBBB',
    '...BBBWDBBBWDBBB',
    '...BBBDDBBBDDBBB',
    '...BPPBBBBBBBPPB',
    'B..BBBBBBBBBBBBB',
    'BB.BBBBBBBBBBBBB',
    '.BBBBBBBBBBBBBBB',
    '....BBBBBBBBBBB.',
    '....BB.BB.BB.BB.',
    '....BB.BB.BB.BB.')
$sprBlink = @() + $sprIdle
$sprBlink[5] = '...BBBBBBBBBBBBB'
$sprBlink[6] = '...BBBDDBBBDDBBB'
$sprWalkA = @() + $sprIdle
$sprWalkA[13] = '.......BB....BB.'
$sprWalkB = @() + $sprIdle
$sprWalkB[13] = '....BB....BB....'
$sprWalkB[8]  = '...BBBBBBBBBBBBB'
$sprWalkB[9]  = 'B..BBBBBBBBBBBBB'
$sprWalkB[10] = 'BBBBBBBBBBBBBBBB'
$sprSleep = @('................') + $sprBlink[0..11] + @('....BBBBBBBBBBB.')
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
public static class DotPetNative {
    [StructLayout(LayoutKind.Sequential)] public struct POINT { public int X; public int Y; }
    [DllImport("user32.dll")] public static extern bool GetCursorPos(out POINT p);
    [DllImport("user32.dll")] public static extern int GetWindowLong(IntPtr h, int i);
    [DllImport("user32.dll")] public static extern int SetWindowLong(IntPtr h, int i, int v);
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
}
"@

    # Korean UI text built from code points (keeps this file ASCII)
    $txtTitle = -join [char[]](0xB3C4, 0xD2B8, 0x0020, 0xD3AB)   # "dot pet"
    $script:txtSleep = -join [char[]](0xC7AC, 0xC6B0, 0xAE30)   # "put to sleep"
    $script:txtWake  = -join [char[]](0xAE68, 0xC6B0, 0xAE30)   # "wake up"
    $txtJump  = -join [char[]](0xC810, 0xD504)   # "jump"
    $txtAuto  = -join [char[]](0xC708, 0xB3C4, 0xC6B0, 0x0020, 0xC2DC, 0xC791, 0xD560, 0x0020, 0xB54C, 0x0020, 0xC790, 0xB3D9, 0x0020, 0xC2E4, 0xD589)   # "run when Windows starts"
    $txtQuit  = -join [char[]](0xC885, 0xB8CC)   # "quit"
    # things the pet says when clicked -- add or remove lines freely
    $script:lines = @(
        (-join [char[]](0xC624, 0xB298, 0xB3C4, 0x0020, 0xD654, 0xC774, 0xD305, 0x0021)),          # "you can do it today"
        (-join [char[]](0xBB3C, 0x0020, 0xD55C, 0x0020, 0xC794, 0x0020, 0xB9C8, 0xC154, 0xC694)),          # "have a glass of water"
        (-join [char[]](0xC7A0, 0xAE50, 0x0020, 0xC2A4, 0xD2B8, 0xB808, 0xCE6D, 0x0020, 0xC5B4, 0xB54C, 0xC694, 0x003F)),    # "how about a quick stretch?"
        (-join [char[]](0xC798, 0xD558, 0xACE0, 0x0020, 0xC788, 0xC5B4, 0xC694)),            # "you are doing well"
        (-join [char[]](0xC870, 0xAE08, 0x0020, 0xC26C, 0xC5C8, 0xB2E4, 0x0020, 0xD574, 0xC694)),         # "take a short break"
        (-join [char[]](0xD55C, 0x0020, 0xAC78, 0xC74C, 0xC529, 0x0020, 0xAC00, 0xC694))            # "one step at a time"
    )

    $script:rand = New-Object System.Random
    $conv = New-Object System.Windows.Media.BrushConverter
    $script:colorHex = @{ 'B' = $script:BodyColor; 'D' = $script:EyeColor; 'W' = $script:ShineColor; 'P' = $script:CheekColor }
    $script:brush = @{}
    foreach ($k in @($script:colorHex.Keys)) {
        $b = $conv.ConvertFromString($script:colorHex[$k]); $b.Freeze(); $script:brush[$k] = $b
    }

    $px = [double]$script:Pixel
    $script:spriteW = 16 * $px
    $script:spriteH = 14 * $px
    $bubbleH        = 44.0
    $script:winW    = [Math]::Max($script:spriteW + 40, 210)
    $script:winH    = $script:spriteH + $bubbleH
    $script:padX    = ($script:winW - $script:spriteW) / 2

    # one Canvas per animation frame; runs of the same color become one rectangle
    function New-Frame([string[]]$rows) {
        $c = New-Object System.Windows.Controls.Canvas
        $c.Width = $script:spriteW; $c.Height = $script:spriteH
        $c.IsHitTestVisible = $false
        $c.Visibility = 'Collapsed'
        for ($r = 0; $r -lt $rows.Count; $r++) {
            $row = $rows[$r]
            $i = 0
            while ($i -lt $row.Length) {
                $ch = [string]$row[$i]
                $j = $i + 1
                while ($j -lt $row.Length -and [string]$row[$j] -eq $ch) { $j++ }
                if ($script:brush.ContainsKey($ch)) {
                    $rect = New-Object System.Windows.Shapes.Rectangle
                    $rect.Width = ($j - $i) * $px; $rect.Height = $px
                    $rect.Fill = $script:brush[$ch]
                    [System.Windows.Controls.Canvas]::SetLeft($rect, $i * $px)
                    [System.Windows.Controls.Canvas]::SetTop($rect, $r * $px)
                    [void]$c.Children.Add($rect)
                }
                $i = $j
            }
        }
        return $c
    }

    # ---- small transparent window that holds the pet ----
    $script:win = New-Object System.Windows.Window
    $script:win.Title              = $txtTitle
    $script:win.WindowStyle        = 'None'
    $script:win.ResizeMode         = 'NoResize'
    $script:win.AllowsTransparency = $true
    $script:win.Background         = [System.Windows.Media.Brushes]::Transparent
    $script:win.Topmost            = $true
    $script:win.ShowInTaskbar      = $false
    $script:win.ShowActivated      = $false
    $script:win.Width  = $script:winW
    $script:win.Height = $script:winH
    $script:win.SnapsToDevicePixels = $true
    $script:win.UseLayoutRounding   = $true

    $root = New-Object System.Windows.Controls.Grid
    $r0 = New-Object System.Windows.Controls.RowDefinition; $r0.Height = New-Object System.Windows.GridLength($bubbleH)
    $r1 = New-Object System.Windows.Controls.RowDefinition; $r1.Height = New-Object System.Windows.GridLength($script:spriteH)
    $root.RowDefinitions.Add($r0); $root.RowDefinitions.Add($r1)

    # speech bubble
    $script:bubble = New-Object System.Windows.Controls.Border
    $script:bubble.Background      = [System.Windows.Media.Brushes]::White
    $script:bubble.BorderBrush     = $script:brush['D']
    $script:bubble.BorderThickness = New-Object System.Windows.Thickness(2)
    $script:bubble.CornerRadius    = New-Object System.Windows.CornerRadius(8)
    $script:bubble.Padding         = New-Object System.Windows.Thickness(9, 4, 9, 5)
    $script:bubble.Margin          = New-Object System.Windows.Thickness(0, 0, 0, 6)
    $script:bubble.HorizontalAlignment = 'Center'
    $script:bubble.VerticalAlignment   = 'Bottom'
    $script:bubble.IsHitTestVisible    = $false
    $script:bubble.Visibility          = 'Hidden'
    $script:bubbleText = New-Object System.Windows.Controls.TextBlock
    $script:bubbleText.FontFamily = New-Object System.Windows.Media.FontFamily('Malgun Gothic')
    $script:bubbleText.FontSize   = 13
    $script:bubbleText.FontWeight = 'Bold'
    $script:bubbleText.Foreground = $script:brush['D']
    $script:bubble.Child = $script:bubbleText
    [System.Windows.Controls.Grid]::SetRow($script:bubble, 0)
    [void]$root.Children.Add($script:bubble)

    # sprite holder (flips left/right)
    $script:holder = New-Object System.Windows.Controls.Canvas
    $script:holder.Width = $script:spriteW; $script:holder.Height = $script:spriteH
    $script:holder.HorizontalAlignment = 'Center'
    $script:holder.Cursor = [System.Windows.Input.Cursors]::Hand
    $script:holder.RenderTransformOrigin = New-Object System.Windows.Point(0.5, 0.5)
    $script:flip = New-Object System.Windows.Media.ScaleTransform(1, 1)
    $script:holder.RenderTransform = $script:flip
    [System.Windows.Media.RenderOptions]::SetEdgeMode($script:holder, [System.Windows.Media.EdgeMode]::Aliased)
    [System.Windows.Controls.Grid]::SetRow($script:holder, 1)

    # almost invisible backing, so the whole sprite box can be clicked and dragged
    $hit = New-Object System.Windows.Shapes.Rectangle
    $hit.Width = $script:spriteW; $hit.Height = $script:spriteH
    $hit.Fill = $conv.ConvertFromString('#01FFFFFF')
    [void]$script:holder.Children.Add($hit)

    $script:frames = @{
        idle  = (New-Frame $sprIdle)
        blink = (New-Frame $sprBlink)
        walkA = (New-Frame $sprWalkA)
        walkB = (New-Frame $sprWalkB)
        sleep = (New-Frame $sprSleep)
    }
    foreach ($f in $script:frames.Values) { [void]$script:holder.Children.Add($f) }
    [void]$root.Children.Add($script:holder)
    $script:win.Content = $root

    $script:curFrame = ''
    function Show-Frame([string]$name) {
        if ($name -eq $script:curFrame) { return }
        if ($script:curFrame) { $script:frames[$script:curFrame].Visibility = 'Collapsed' }
        $script:frames[$name].Visibility = 'Visible'
        $script:curFrame = $name
    }
    function Show-Bubble([string]$text, [double]$seconds) {
        $script:bubbleText.Text = $text
        $script:bubble.Visibility = 'Visible'
        $script:bubbleUntil = $script:clock.Elapsed.TotalSeconds + $seconds
    }
    function Hide-Bubble { $script:bubble.Visibility = 'Hidden'; $script:bubbleUntil = 0.0 }

    function Set-PetState([string]$name, [double]$seconds) {
        $script:state = $name
        $script:stateLeft = $seconds
        if ($name -eq 'sleep') { Show-Bubble 'Z z z' $seconds } elseif ($script:bubbleText.Text -eq 'Z z z') { Hide-Bubble }
    }
    function Start-PetJump {
        if ($script:state -eq 'sleep') { Set-PetState 'idle' 1.0 }
        if ($script:vy -eq 0) { $script:vy = -1.0 * $script:JumpPower; $script:y -= 1 }
    }

    # ---- start position: bottom of the main screen, above the taskbar ----
    $script:clock = [System.Diagnostics.Stopwatch]::StartNew()
    $script:prev  = 0.0
    $script:bubbleUntil = 0.0
    $wa = [System.Windows.SystemParameters]::WorkArea
    $script:x  = $wa.Left + ($wa.Width - $script:winW) * (0.3 + 0.4 * $script:rand.NextDouble())
    $script:y  = $wa.Bottom - $script:winH
    $script:vy = 0.0
    $script:dir = 1
    $script:state = 'idle'
    $script:stateLeft = 1.5
    $script:dragging = $false
    $script:dragMoved = $false
    $script:win.Left = $script:x
    $script:win.Top  = $script:y
    Show-Frame 'idle'
    $script:win.Show()

    # WS_EX_TOOLWINDOW: keep the pet out of Alt-Tab
    $script:hwnd = (New-Object System.Windows.Interop.WindowInteropHelper($script:win)).Handle
    $ex = [DotPetNative]::GetWindowLong($script:hwnd, -20)
    [void][DotPetNative]::SetWindowLong($script:hwnd, -20, ($ex -bor 0x80))

    # screen pixels -> WPF units (matters when display scaling is 125%, 150% ...)
    $script:dpi = 1.0
    $src = [System.Windows.PresentationSource]::FromVisual($script:win)
    if ($src -and $src.CompositionTarget) { $script:dpi = $src.CompositionTarget.TransformFromDevice.M11 }
    function Get-CursorDip {
        $p = New-Object 'DotPetNative+POINT'
        [void][DotPetNative]::GetCursorPos([ref]$p)
        return @(($p.X * $script:dpi), ($p.Y * $script:dpi))
    }

    # ---- tray icon and menu ----
    function New-PetIcon {
        $bmp = New-Object System.Drawing.Bitmap(32, 32)
        $g = [System.Drawing.Graphics]::FromImage($bmp)
        for ($r = 0; $r -lt $sprIdle.Count; $r++) {
            $row = $sprIdle[$r]
            for ($i = 0; $i -lt $row.Length; $i++) {
                $ch = [string]$row[$i]
                if ($script:colorHex.ContainsKey($ch)) {
                    $col = [System.Drawing.ColorTranslator]::FromHtml($script:colorHex[$ch])
                    $br = New-Object System.Drawing.SolidBrush($col)
                    $g.FillRectangle($br, $i * 2, $r * 2 + 2, 2, 2)
                    $br.Dispose()
                }
            }
        }
        $g.Dispose()
        return [System.Drawing.Icon]::FromHandle($bmp.GetHicon())
    }

    $script:runKey  = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
    $script:runName = 'CareerCatcherDotPet'
    $script:runCmd  = 'powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -STA -File "' + $PSCommandPath + '"'

    $script:tray = New-Object System.Windows.Forms.NotifyIcon
    $script:tray.Icon = New-PetIcon
    $script:tray.Text = $txtTitle
    $script:menu = New-Object System.Windows.Forms.ContextMenuStrip
    $script:itemJump  = $script:menu.Items.Add($txtJump)
    $script:itemSleep = $script:menu.Items.Add($script:txtSleep)
    [void]$script:menu.Items.Add((New-Object System.Windows.Forms.ToolStripSeparator))
    $script:itemAuto  = $script:menu.Items.Add($txtAuto)
    $script:itemQuit  = $script:menu.Items.Add($txtQuit)
    $script:itemAuto.Checked = [bool](Get-ItemProperty -Path $script:runKey -Name $script:runName -ErrorAction SilentlyContinue)

    $script:menu.Add_Opening({
        if ($script:state -eq 'sleep') { $script:itemSleep.Text = $script:txtWake } else { $script:itemSleep.Text = $script:txtSleep }
    })
    $script:itemJump.Add_Click({ Start-PetJump })
    $script:itemSleep.Add_Click({
        if ($script:state -eq 'sleep') { Set-PetState 'idle' 1.5 } else { Set-PetState 'sleep' 600 }
    })
    $script:itemAuto.Add_Click({
        try {
            if ($script:itemAuto.Checked) {
                Remove-ItemProperty -Path $script:runKey -Name $script:runName -ErrorAction Stop
                $script:itemAuto.Checked = $false
            } else {
                Set-ItemProperty -Path $script:runKey -Name $script:runName -Value $script:runCmd -ErrorAction Stop
                $script:itemAuto.Checked = $true
            }
        } catch { }
    })
    $script:itemQuit.Add_Click({ $script:tray.Visible = $false; $script:win.Close() })
    $script:tray.ContextMenuStrip = $script:menu
    $script:tray.Visible = $true

    # ---- mouse: drag to carry, click to talk, double-click to jump, right-click for menu ----
    $script:holder.Add_MouseLeftButtonDown({
        param($s, $e)
        try {
            if ($e.ClickCount -ge 2) { Start-PetJump; return }
            $c = Get-CursorDip
            $script:offX = $c[0] - $script:x
            $script:offY = $c[1] - $script:y
            $script:downX = $c[0]; $script:downY = $c[1]
            $script:dragging = $true
            $script:dragMoved = $false
            [void]$script:holder.CaptureMouse()
        } catch { }
    })
    $script:holder.Add_MouseLeftButtonUp({
        param($s, $e)
        try {
            if (-not $script:dragging) { return }
            $script:dragging = $false
            $script:holder.ReleaseMouseCapture()
            if (-not $script:dragMoved) {
                if ($script:state -eq 'sleep') { Set-PetState 'idle' 2.0 }
                else {
                    Show-Bubble $script:lines[$script:rand.Next($script:lines.Count)] $script:TalkSeconds
                    Set-PetState 'idle' $script:TalkSeconds
                }
            }
        } catch { }
    })
    $script:holder.Add_LostMouseCapture({ $script:dragging = $false })
    $script:holder.Add_MouseRightButtonUp({
        try {
            [void][DotPetNative]::SetForegroundWindow($script:hwnd)
            $script:menu.Show([System.Windows.Forms.Cursor]::Position)
        } catch { }
    })

    # ---- animation ----
    $timer = New-Object System.Windows.Threading.DispatcherTimer
    $timer.Interval = [TimeSpan]::FromMilliseconds(30)
    $timer.Add_Tick({
        try {
            $now = $script:clock.Elapsed.TotalSeconds
            $dt  = $now - $script:prev
            $script:prev = $now
            if ($dt -gt 0.1) { $dt = 0.1 }

            $wa = [System.Windows.SystemParameters]::WorkArea
            $ground = $wa.Bottom - $script:winH
            $minX = $wa.Left - $script:padX
            $maxX = $wa.Right - $script:padX - $script:spriteW
            $onGround = $false

            if ($script:dragging) {
                $c = Get-CursorDip
                if ([Math]::Abs($c[0] - $script:downX) + [Math]::Abs($c[1] - $script:downY) -gt 4) {
                    $script:dragMoved = $true
                    if ($script:state -eq 'sleep') { Set-PetState 'idle' 1.5 }
                }
                if ($script:dragMoved) {
                    $script:x = $c[0] - $script:offX
                    $script:y = $c[1] - $script:offY
                }
                $script:vy = 0.0
            }
            elseif ($script:y -lt $ground -or $script:vy -lt 0) {
                # in the air: fall back to the ground
                $script:vy += 1500 * $dt
                $script:y  += $script:vy * $dt
                if ($script:y -ge $ground) { $script:y = $ground; $script:vy = 0.0 }
            }
            else {
                $script:y = $ground
                $script:vy = 0.0
                $onGround = $true
            }

            if ($onGround) {
                $script:stateLeft -= $dt
                if ($script:state -eq 'walk') {
                    $script:x += $script:dir * $script:WalkSpeed * $dt
                    if ($script:x -le $minX) { $script:x = $minX; $script:dir = 1 }
                    if ($script:x -ge $maxX) { $script:x = $maxX; $script:dir = -1 }
                    if ($script:stateLeft -le 0) { Set-PetState 'idle' (1.5 + 2.5 * $script:rand.NextDouble()) }
                }
                elseif ($script:stateLeft -le 0) {
                    # idle or sleep ended: decide what to do next
                    $pick = $script:rand.NextDouble()
                    if ($pick -lt 0.60) {
                        if ($script:rand.Next(2) -eq 0) { $script:dir = 1 } else { $script:dir = -1 }
                        Set-PetState 'walk' (2 + 4 * $script:rand.NextDouble())
                    }
                    elseif ($pick -lt 0.72) { Set-PetState 'idle' 1.2; Start-PetJump }
                    elseif ($pick -lt 0.80) { Set-PetState 'sleep' (8 + 12 * $script:rand.NextDouble()) }
                    else { Set-PetState 'idle' (1.5 + 2.5 * $script:rand.NextDouble()) }
                }
            }

            if ($script:x -lt $minX) { $script:x = $minX }
            if ($script:x -gt $maxX) { $script:x = $maxX }
            $script:win.Left = $script:x
            $script:win.Top  = $script:y
            $script:flip.ScaleX = $script:dir

            if ($script:state -eq 'sleep' -and $onGround) { Show-Frame 'sleep' }
            elseif ($script:state -eq 'walk' -and $onGround) {
                if (([int][Math]::Floor($now / 0.18)) % 2 -eq 0) { Show-Frame 'walkA' } else { Show-Frame 'walkB' }
            }
            elseif (-not $onGround) { Show-Frame 'walkA' }
            elseif (($now % 4.0) -lt 0.15) { Show-Frame 'blink' }
            else { Show-Frame 'idle' }

            if ($script:bubbleUntil -gt 0 -and $now -ge $script:bubbleUntil) { Hide-Bubble }
            if (-not $script:win.Topmost) { $script:win.Topmost = $true }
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
        [void][System.Windows.Forms.MessageBox]::Show("Dot pet could not start:`n" + $_.Exception.Message, 'dot-pet')
    } catch { }
}
finally {
    if ($script:tray) { $script:tray.Visible = $false; $script:tray.Dispose() }
    try { $mutex.ReleaseMutex() } catch { }
}
