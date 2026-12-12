# Forest campfire - tray launcher for Windows 10/11 (Windows PowerShell 5.1).
# Lives in the notification area (the "^" next to the clock).
# Menu: turn on / turn off / run at startup / quit.
# This file is ASCII-only on purpose, so it runs the same under any code page.
param([switch]$IconOnly)   # -IconOnly : start with the tray icon only (used at Windows startup)

$created = $false
$mutex = New-Object System.Threading.Mutex($true, 'CareerCatcherCampfire', [ref]$created)
if (-not $created) { exit }   # already running

# ---- settings you can change -------------------------------------------
$script:WindowSize = '1280,800'   # size of the campfire window
$script:FullScreen = $false       # $true : open full screen (leave with F11)
# -------------------------------------------------------------------------

$script:Html    = Join-Path $PSScriptRoot 'index.html'
$script:BrowserData = Join-Path $env:LOCALAPPDATA 'CareerCatcherCampfire\browser'
$script:RunKey  = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
$script:RunName = 'CareerCatcherCampfire'
$script:proc    = $null

try {
    Add-Type -AssemblyName System.Windows.Forms
    Add-Type -AssemblyName System.Drawing

    # Korean UI text built from code points (keeps this file ASCII)
    $txtTitle = -join [char[]](0xC232, 0xC18D, 0x20, 0xC7A5, 0xC791, 0xBD88)          # "forest campfire"
    $txtOn    = -join [char[]](0xCF1C, 0xAE30)                                        # "turn on"
    $txtOff   = -join [char[]](0xB044, 0xAE30)                                        # "turn off"
    $txtAuto  = -join [char[]](0xC790, 0xB3D9, 0x20, 0xC2E4, 0xD589)                  # "run at startup"
    $txtQuit  = -join [char[]](0xC885, 0xB8CC)                                        # "quit"
    $txtNoBrowser = (-join [char[]](0xC7A5, 0xC791, 0xBD88, 0xC744, 0x20, 0xC5F4, 0x20, 0xC218, 0x20, 0xC5C6, 0xC2B5, 0xB2C8, 0xB2E4)) +
        '. Edge / Chrome ' + (-join [char[]](0xC774, 0x20, 0xD544, 0xC694, 0xD569, 0xB2C8, 0xB2E4)) + '.'

    function Find-Browser {
        $list = @(
            (Join-Path ${env:ProgramFiles(x86)} 'Microsoft\Edge\Application\msedge.exe'),
            (Join-Path $env:ProgramFiles 'Microsoft\Edge\Application\msedge.exe'),
            (Join-Path $env:ProgramFiles 'Google\Chrome\Application\chrome.exe'),
            (Join-Path ${env:ProgramFiles(x86)} 'Google\Chrome\Application\chrome.exe'),
            (Join-Path $env:LOCALAPPDATA 'Google\Chrome\Application\chrome.exe'))
        foreach ($p in $list) { if ($p -and (Test-Path $p)) { return $p } }
        return $null
    }

    function Test-FireOn { return ($script:proc -and -not $script:proc.HasExited) }

    function Start-Fire {
        if (Test-FireOn) { return }
        $exe = Find-Browser
        if (-not $exe -or -not (Test-Path $script:Html)) {
            [void][System.Windows.Forms.MessageBox]::Show($txtNoBrowser + "`n" + $script:Html, $txtTitle)
            return
        }
        $url  = ([System.Uri]$script:Html).AbsoluteUri
        # Own profile folder: the window becomes its own process, so "turn off" can close it.
        $browserArgs = @("--app=$url", "--user-data-dir=`"$($script:BrowserData)`"", '--no-first-run',
                  '--no-default-browser-check', '--autoplay-policy=no-user-gesture-required')
        if ($script:FullScreen) { $browserArgs += '--start-fullscreen' } else { $browserArgs += "--window-size=$($script:WindowSize)" }
        $script:proc = Start-Process -FilePath $exe -ArgumentList $browserArgs -PassThru
    }

    function Stop-Fire {
        if (-not (Test-FireOn)) { $script:proc = $null; return }
        try { [void]$script:proc.CloseMainWindow() } catch { }
        if (-not $script:proc.WaitForExit(2500)) {
            try { & taskkill.exe /PID $script:proc.Id /T /F | Out-Null } catch { }
        }
        $script:proc = $null
    }

    function Test-AutoStart {
        $v = Get-ItemProperty -Path $script:RunKey -Name $script:RunName -ErrorAction SilentlyContinue
        return [bool]$v
    }

    function Set-AutoStart([bool]$on) {
        if ($on) {
            $cmd = 'powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -STA -File "' + $PSCommandPath + '" -IconOnly'
            Set-ItemProperty -Path $script:RunKey -Name $script:RunName -Value $cmd
        } else {
            Remove-ItemProperty -Path $script:RunKey -Name $script:RunName -ErrorAction SilentlyContinue
        }
    }

    # ---- tray icon: a small flame ----
    $bmp = New-Object System.Drawing.Bitmap(32, 32)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $outer = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 255, 122, 40))
    $inner = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 255, 222, 120))
    $wood  = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(255, 122, 72, 40), 4)
    $g.DrawLine($wood, 4, 25, 28, 30)
    $g.DrawLine($wood, 4, 30, 28, 25)
    $g.FillEllipse($outer, 7, 11, 18, 16)
    $g.FillPolygon($outer, [System.Drawing.Point[]]@(
        (New-Object System.Drawing.Point(8, 17)), (New-Object System.Drawing.Point(17, 1)), (New-Object System.Drawing.Point(24, 17))))
    $g.FillEllipse($inner, 12, 17, 8, 9)
    $g.FillPolygon($inner, [System.Drawing.Point[]]@(
        (New-Object System.Drawing.Point(12, 21)), (New-Object System.Drawing.Point(16, 11)), (New-Object System.Drawing.Point(20, 21))))
    $g.Dispose()

    $script:notify = New-Object System.Windows.Forms.NotifyIcon
    $script:notify.Icon = [System.Drawing.Icon]::FromHandle($bmp.GetHicon())
    $script:notify.Text = $txtTitle

    $menu = New-Object System.Windows.Forms.ContextMenuStrip
    $script:miOn   = $menu.Items.Add($txtOn)
    $script:miOff  = $menu.Items.Add($txtOff)
    [void]$menu.Items.Add((New-Object System.Windows.Forms.ToolStripSeparator))
    $script:miAuto = $menu.Items.Add($txtAuto)
    [void]$menu.Items.Add((New-Object System.Windows.Forms.ToolStripSeparator))
    $script:miQuit = $menu.Items.Add($txtQuit)

    $script:miOn.Add_Click({ Start-Fire })
    $script:miOff.Add_Click({ Stop-Fire })
    $script:miAuto.Add_Click({ Set-AutoStart (-not (Test-AutoStart)) })
    $script:miQuit.Add_Click({
        Stop-Fire
        $script:notify.Visible = $false
        [System.Windows.Forms.Application]::Exit()
    })
    # refresh the menu state each time it opens
    $menu.Add_Opening({
        $on = Test-FireOn
        $script:miOn.Enabled   = -not $on
        $script:miOff.Enabled  = $on
        $script:miAuto.Checked = Test-AutoStart
    })
    $script:notify.ContextMenuStrip = $menu
    # double-click the icon: toggle on / off
    $script:notify.Add_MouseDoubleClick({ if (Test-FireOn) { Stop-Fire } else { Start-Fire } })
    $script:notify.Visible = $true

    if (-not $IconOnly) { Start-Fire }
    [System.Windows.Forms.Application]::Run()
}
catch {
    try {
        Add-Type -AssemblyName System.Windows.Forms
        [void][System.Windows.Forms.MessageBox]::Show("Campfire could not start:`n" + $_.Exception.Message, 'campfire')
    } catch { }
}
finally {
    if ($script:notify) { $script:notify.Visible = $false; $script:notify.Dispose() }
    try { $mutex.ReleaseMutex() } catch { }
}
