# MovieMax installer for Windows
#
#   irm https://raw.githubusercontent.com/EesaraMegasooriya/MovieMax/main/install.ps1 | iex
#
# Downloads the latest MovieMax release from GitHub, checks it against
# GitHub's SHA-256 checksum, installs it for the current user (no admin
# rights needed) and opens it.
#
# Everything runs inside a script block, so an error never closes the
# PowerShell window the command was pasted into. The file is plain ASCII;
# special characters are built from their code points, so it reads the
# same in every Windows PowerShell version.

& {
  $ErrorActionPreference = 'Stop'
  $ProgressPreference = 'SilentlyContinue' # the built-in progress bar slows downloads a lot

  $Repo = 'EesaraMegasooriya/MovieMax'
  $AssetName = 'MovieMax-Setup.exe'
  $Parts = 8

  # -- Look -------------------------------------------------------------------
  $Esc = [char]27
  $Full = [string][char]0x2588   # full block
  $Light = [string][char]0x2591  # light shade
  $Dark = [string][char]0x2593   # dark shade
  $Tick = [string][char]0x221A   # check mark that every console font has
  $Dot = [string][char]0x2022
  $Line = [string][char]0x2500
  $Spin = @('|', '/', '-', '\')

  # 256-colour ANSI when the console supports it, otherwise classic colours
  $Ansi = $false
  try { $Ansi = [bool]$Host.UI.SupportsVirtualTerminal } catch {}
  $Gradient = @(51, 45, 39, 33, 27, 21)
  $GradientClassic = @('White', 'Cyan', 'Cyan', 'DarkCyan', 'DarkCyan', 'Gray')

  function Paint([string]$Text, [int]$Code256, [string]$Classic = 'Gray', [switch]$Bold) {
    if ($Ansi) {
      $b = if ($Bold) { '1;' } else { '' }
      Write-Host -NoNewline ("$Esc[$b" + "38;5;$Code256" + "m$Text$Esc[0m")
    } else {
      Write-Host -NoNewline $Text -ForegroundColor $Classic
    }
  }
  function Say([string]$Text = '') { Write-Host $Text }
  function Ok([string]$Text) { Write-Host -NoNewline '  '; Paint $Tick 48 'Green' -Bold; Say " $Text" }
  function Fail([string]$Message) { throw $Message }
  function Pause-Fx([int]$Ms) { Start-Sleep -Milliseconds $Ms }
  function Set-Cursor([bool]$Visible) { try { [Console]::CursorVisible = $Visible } catch {} }
  function Clear-Row { Write-Host -NoNewline ("`r" + (' ' * 100) + "`r") }

  # Logo pieces, written with ASCII stand-ins for the box characters
  $LetterRows = @{
    'M' = @('###]   ###]', '####] ####|', '##[####[##|', '##|{##[}##|', '##| {=} ##|', '{=}     {=}')
    'O' = @(' ######] ', '##[===##]', '##|   ##|', '##|   ##|', '{######[}', ' {=====} ')
    'V' = @('##]   ##]', '##|   ##|', '##|   ##|', '{##] ##[}', ' {####[} ', '  {===}  ')
    'I' = @('##]', '##|', '##|', '##|', '##|', '{=}')
    'E' = @('#######]', '##[====}', '#####]  ', '##[==}  ', '#######]', '{======}')
    'A' = @(' #####] ', '##[==##]', '#######|', '##[==##|', '##|  ##|', '{=}  {=}')
    'X' = @('##]  ##]', '{##]##[}', ' {###[} ', ' ##[##] ', '##[} ##]', '{=}  {=}')
  }
  $LetterMap = @{
    '#' = [char]0x2588; ']' = [char]0x2557; '[' = [char]0x2554; '=' = [char]0x2550
    '|' = [char]0x2551; '}' = [char]0x255D; '{' = [char]0x255A
  }
  $Word = @('M', 'O', 'V', 'I', 'E', 'M', 'A', 'X')
  $Pieces = @{}
  foreach ($k in $LetterRows.Keys) {
    $Pieces[$k] = @($LetterRows[$k] | ForEach-Object {
        -join ($_.ToCharArray() | ForEach-Object {
            $c = [string]$_
            if ($LetterMap.ContainsKey($c)) { $LetterMap[$c] } else { $_ }
          })
      })
  }

  # One frame of the logo: the first $Shown letters, letter $Hi in white
  function Get-LogoFrame([int]$Shown, [int]$Hi) {
    $lines = for ($row = 0; $row -lt 6; $row++) {
      $sb = New-Object Text.StringBuilder
      [void]$sb.Append("  $Esc[1m")
      for ($p = 0; $p -lt $Word.Count; $p++) {
        $piece = $Pieces[$Word[$p]][$row]
        if ($p -ge $Shown) { [void]$sb.Append(' ' * $piece.Length); continue }
        $code = if ($p -eq $Hi) { 231 } else { $Gradient[$row] }
        [void]$sb.Append("$Esc[38;5;$code" + "m$piece")
      }
      [void]$sb.Append("$Esc[0m$Esc[K")
      $sb.ToString()
    }
    $lines -join "`n"
  }

  # Type text one character at a time, with a block cursor
  function Write-Typed([string]$Text, [int]$Code, [string]$Classic, [switch]$Bold) {
    if (-not $Ansi) { Paint $Text $Code $Classic -Bold:$Bold; return }
    $b = if ($Bold) { '1;' } else { '' }
    foreach ($ch in $Text.ToCharArray()) {
      Write-Host -NoNewline ("$Esc[$b" + "38;5;$Code" + "m$ch$Esc[38;5;39m$Full$Esc[0m`b")
      Start-Sleep -Milliseconds 35
    }
    Write-Host -NoNewline " `b"
  }

  function Show-Banner {
    Say
    if ($Ansi) {
      # Build the word letter by letter; each new letter lands in white
      Write-Host (Get-LogoFrame 0 -1)
      for ($k = 1; $k -le 8; $k++) {
        Write-Host ("$Esc[6A" + (Get-LogoFrame $k ($k - 1)))
        Start-Sleep -Milliseconds 70
      }
      # A light sweep across the finished logo
      foreach ($h in @(0, 1, 2, 3, 4, 5, 6, 7, -1)) {
        Write-Host ("$Esc[6A" + (Get-LogoFrame 8 $h))
        Start-Sleep -Milliseconds 45
      }
    } else {
      for ($row = 0; $row -lt 6; $row++) {
        $text = -join ($Word | ForEach-Object { $Pieces[$_][$row] })
        Write-Host -NoNewline '  '
        Paint $text ($Gradient[$row]) ($GradientClassic[$row]) -Bold
        Say
        Pause-Fx 60
      }
    }
    Say
    Write-Host -NoNewline '  '
    Write-Typed 'developed by ' 245 'DarkGray'
    Write-Typed 'Eesara' 39 'Cyan' -Bold
    Say
    Pause-Fx 100
    Write-Host -NoNewline '  '; Paint 'Movies & TV in one app - Sinhala & English subtitles' 240 'DarkGray'; Say
    # The rule draws itself from left to right
    Write-Host -NoNewline '  '
    for ($i = 0; $i -lt 13; $i++) {
      Paint ($Line * 5) 238 'DarkGray'
      if ($Ansi) { Start-Sleep -Milliseconds 12 }
    }
    Say
    Say
    Pause-Fx 100
  }

  # Runs a script block in the background while a spinner turns.
  # Styles: dots (looking), pulse (checking), bounce (installing)
  $Spinners = @{
    dots   = @('|', '/', '-', '\')
    pulse  = @('.  ', '.. ', '...', ' ..', '  .', '   ')
    bounce = @('[=    ]', '[ =   ]', '[  =  ]', '[   = ]', '[    =]', '[   = ]', '[  =  ]', '[ =   ]')
  }
  function Invoke-WithSpinner([string]$Message, [scriptblock]$Work, $Arguments = @(), [string]$Style = 'dots') {
    $frames = $Spinners[$Style]
    $job = Start-Job -ScriptBlock $Work -ArgumentList $Arguments
    $f = 0
    while ($job.State -eq 'Running' -or $job.State -eq 'NotStarted') {
      Write-Host -NoNewline "`r  "
      Paint ($frames[$f % $frames.Count]) 39 'Cyan' -Bold
      # the message gently pulses between two shades
      if ([math]::Floor($f / 6) % 2 -eq 0) { Paint " $Message" 255 'White' } else { Paint " $Message" 245 'Gray' }
      $f++
      Start-Sleep -Milliseconds 90
    }
    Clear-Row
    try {
      return Receive-Job -Job $job -Wait -ErrorAction Stop
    } finally {
      Remove-Job -Job $job -Force -ErrorAction SilentlyContinue
    }
  }

  # Progress bar; a bright shimmer runs along the filled part while it grows
  function Show-Bar([long]$Got, [long]$Total, [double]$Secs, [int]$Frame) {
    $width = 32
    $pct = [math]::Floor($Got * 100 / $Total)
    $fill = [int][math]::Floor($Got * $width / $Total)
    $shine = -5
    if ($fill -gt 0 -and $Got -lt $Total) { $shine = $Frame % ($fill + 6) }
    Write-Host -NoNewline "`r  "
    Paint ($Spin[$Frame % 4]) 39 'Cyan' -Bold
    Write-Host -NoNewline ' '
    if ($Ansi) {
      # one write per frame keeps the animation smooth
      $sb = New-Object Text.StringBuilder
      for ($i = 0; $i -lt $width; $i++) {
        $g = [int][math]::Min(5, [math]::Floor($i * 6 / $width))
        if ($i -lt $fill) {
          $code = if ($i -eq $shine -or $i -eq ($shine - 1)) { 195 } else { $Gradient[$g] }
          [void]$sb.Append("$Esc[38;5;$code" + "m$Full")
        } elseif ($i -eq $fill -and $Got -lt $Total) {
          $code = if ($Frame % 2 -eq 0) { 255 } else { 245 }
          [void]$sb.Append("$Esc[38;5;$code" + "m$Dark")
        } else {
          [void]$sb.Append("$Esc[38;5;238m$Light")
        }
      }
      Write-Host -NoNewline ($sb.ToString() + "$Esc[0m")
    } else {
      for ($i = 0; $i -lt $width; $i++) {
        $g = [int][math]::Min(5, [math]::Floor($i * 6 / $width))
        if ($i -lt $fill) {
          $c = if ($i -eq $shine -or $i -eq ($shine - 1)) { 'White' } else { $GradientClassic[$g] }
          Paint $Full 0 $c
        }
        elseif ($i -eq $fill -and $Got -lt $Total) { Paint $Dark 255 'White' }
        else { Paint $Light 238 'DarkGray' }
      }
    }
    Paint (' {0,3}%' -f $pct) 255 'White' -Bold
    $info = '  {0}/{1} MB' -f [math]::Floor($Got / 1MB), [math]::Floor($Total / 1MB)
    if ($Secs -ge 1 -and $Got -gt 0) {
      $bps = $Got / $Secs
      $info += '  {0:N1} MB/s' -f ($bps / 1MB)
      if ($Got -lt $Total) {
        $left = [math]::Ceiling(($Total - $Got) / $bps)
        $info += '  {0}m {1}s left' -f [math]::Floor($left / 60), ($left % 60)
      }
    }
    Paint ($info + '      ') 245 'Gray'
  }

  # Finish: twinkling sparkles, then the box draws itself
  function Show-Finish([string]$Version) {
    $box = 45
    Say
    if ($Ansi) {
      $stars = @{ 0 = @('*', 51); 3 = @('+', 226); 5 = @('*', 39); 8 = @('.', 213) }
      for ($f = 0; $f -lt 14; $f++) {
        $sb = New-Object Text.StringBuilder
        [void]$sb.Append("`r  ")
        for ($j = 0; $j -lt 23; $j++) {
          $k = ($j * 7 + $f * 3) % 11
          if ($stars.ContainsKey($k)) { [void]$sb.Append("$Esc[1;38;5;$($stars[$k][1])m$($stars[$k][0]) ") }
          else { [void]$sb.Append('  ') }
        }
        Write-Host -NoNewline ($sb.ToString() + "$Esc[0m")
        Start-Sleep -Milliseconds 70
      }
      Say
    }
    Write-Host -NoNewline '  '
    Paint ([string][char]0x250C) 39 'Cyan'
    for ($i = 0; $i -lt 9; $i++) {
      Paint ($Line * 5) 39 'Cyan'
      if ($Ansi) { Start-Sleep -Milliseconds 15 }
    }
    Paint ([string][char]0x2510) 39 'Cyan'; Say
    Write-Host -NoNewline '  '; Paint ([string][char]0x2502) 39 'Cyan'
    $msg = ('  MovieMax {0,-8} is ready. Enjoy!' -f $Version).PadRight($box)
    Paint $msg 255 'White' -Bold
    Paint ([string][char]0x2502) 39 'Cyan'; Say
    Write-Host -NoNewline '  '; Paint ([string][char]0x2514 + ($Line * $box) + [char]0x2518) 39 'Cyan'; Say
    Say
  }

  # -- Find the latest release ------------------------------------------------
  function Get-LatestAsset {
    try {
      $release = Invoke-WithSpinner 'Looking for the latest version...' {
        param($Repo)
        try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 } catch {}
        Invoke-RestMethod -UseBasicParsing `
          -Uri "https://api.github.com/repos/$Repo/releases/latest" `
          -Headers @{ 'User-Agent' = 'MovieMax-Installer' }
      } @($Repo)
    } catch {
      $release = $null
    }
    if (-not $release) { Fail 'Could not reach GitHub. Check your internet connection.' }
    $asset = $release.assets | Where-Object { $_.name -eq $AssetName } | Select-Object -First 1
    if (-not $asset) { Fail "$AssetName was not found in release $($release.tag_name)." }
    [pscustomobject]@{
      Version = [string]$release.tag_name
      Url     = [string]$asset.browser_download_url
      Size    = [long]$asset.size
      Digest  = [string]$asset.digest
    }
  }

  # -- Download in parts, several at once -------------------------------------
  # GitHub slows down each single connection, so the file is fetched in
  # pieces in parallel with curl.exe (built into Windows 10 and 11) and
  # joined afterwards. Without curl.exe it falls back to one connection.
  function Save-Asset($Asset, [string]$Dest, [string]$Curl) {
    $dir = Split-Path -Parent $Dest
    $size = $Asset.Size

    if (-not $Curl) {
      Invoke-WithSpinner 'Downloading (this can take a few minutes)...' {
        param($Url, $Dest)
        $ProgressPreference = 'SilentlyContinue'
        Invoke-WebRequest -UseBasicParsing -Uri $Url -OutFile $Dest -Headers @{ 'User-Agent' = 'MovieMax-Installer' }
      } @($Asset.Url, $Dest) | Out-Null
      return
    }

    $partSize = [long][math]::Ceiling($size / $Parts)
    $ranges = for ($i = 0; $i -lt $Parts; $i++) {
      $start = $i * $partSize
      $end = [math]::Min($start + $partSize, $size) - 1
      [pscustomobject]@{ Index = $i; Start = $start; End = $end; File = (Join-Path $dir "part.$i") }
    }

    # Hidden curl windows on Windows (the option does not exist elsewhere)
    $hidden = @{}
    if ($IsWindows -ne $false) { $hidden.WindowStyle = 'Hidden' }

    function Start-Part($r) {
      $curlArgs = @('-fsSL', '--retry', '5', '--retry-delay', '1', '--connect-timeout', '20',
        '-r', "$($r.Start)-$($r.End)", '-o', "`"$($r.File)`"", "`"$($Asset.Url)`"")
      Start-Process -FilePath $Curl -ArgumentList $curlArgs -PassThru @hidden
    }
    function Test-Part($r) {
      (Test-Path $r.File) -and ((Get-Item $r.File).Length -eq ($r.End - $r.Start + 1))
    }
    function Get-Downloaded {
      $got = [long]0
      foreach ($r in $ranges) { if (Test-Path $r.File) { $got += (Get-Item $r.File).Length } }
      $got
    }

    $clock = [Diagnostics.Stopwatch]::StartNew()
    $procs = @($ranges | ForEach-Object { Start-Part $_ })
    $frame = 0
    while ($procs | Where-Object { -not $_.HasExited }) {
      Show-Bar (Get-Downloaded) $size $clock.Elapsed.TotalSeconds $frame
      $frame++
      Start-Sleep -Milliseconds 200
    }

    # Retry any piece that did not arrive complete
    foreach ($r in $ranges) {
      $tries = 0
      while (-not (Test-Part $r)) {
        $tries++
        if ($tries -gt 3) { Fail 'Download failed. Please run the installer again.' }
        Remove-Item -Force -ErrorAction SilentlyContinue $r.File
        (Start-Part $r).WaitForExit()
      }
    }
    Show-Bar $size $size $clock.Elapsed.TotalSeconds 0
    Clear-Row
    Ok ('Downloaded {0} MB in {1}s' -f [math]::Floor($size / 1MB), [math]::Round($clock.Elapsed.TotalSeconds))

    # Join the pieces
    $out = [IO.File]::Create($Dest)
    try {
      foreach ($r in $ranges) {
        $in = [IO.File]::OpenRead($r.File)
        try { $in.CopyTo($out) } finally { $in.Dispose() }
        Remove-Item -Force $r.File
      }
    } finally {
      $out.Dispose()
    }
  }

  # -- Main -------------------------------------------------------------------
  $tmp = Join-Path ([IO.Path]::GetTempPath()) ('moviemax-install-' + [guid]::NewGuid().ToString('N'))
  New-Item -ItemType Directory -Path $tmp | Out-Null
  Set-Cursor $false
  try {
    Show-Banner

    $asset = Get-LatestAsset
    Ok "Found MovieMax $($asset.Version) for Windows"

    $setup = Join-Path $tmp $AssetName
    $curl = $null
    if ($env:MOVIEMAX_CURL) { $curl = $env:MOVIEMAX_CURL }
    else {
      $c = Get-Command curl.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
      if ($c) { $curl = $c.Source }
    }
    Save-Asset $asset $setup $curl

    # Check the file is exactly the one GitHub published
    if ($asset.Digest -like 'sha256:*') {
      $hash = Invoke-WithSpinner 'Checking the download...' {
        param($Path)
        (Get-FileHash -Algorithm SHA256 -Path $Path).Hash
      } @($setup) 'pulse'
      if (('sha256:' + ([string]$hash).ToLower()) -ne $asset.Digest.ToLower()) {
        Fail 'The download is damaged (checksum mismatch). Please run the installer again.'
      }
      Ok 'Checksum verified (genuine GitHub release)'
    } elseif ((Get-Item $setup).Length -ne $asset.Size) {
      Fail 'The download is incomplete. Please run the installer again.'
    }

    if ($env:MOVIEMAX_INSTALL_TEST) {
      Copy-Item $setup $env:MOVIEMAX_INSTALL_TEST
      Ok "(test mode) saved to $($env:MOVIEMAX_INSTALL_TEST), not installing"
      return
    }

    # Close MovieMax if it is running, so its files can be replaced
    $running = Get-Process -Name MovieMax -ErrorAction SilentlyContinue
    if ($running) {
      $running | Stop-Process -Force
      Start-Sleep -Seconds 2
      Ok 'Closed the running MovieMax'
    }

    # Silent install for the current user only: no admin rights, no UAC prompt
    $code = Invoke-WithSpinner 'Installing...' {
      param($Setup)
      (Start-Process -FilePath $Setup -ArgumentList '/S', '/currentuser' -PassThru -Wait).ExitCode
    } @($setup) 'bounce'
    if ($code -ne 0) { Fail "The installer stopped with error code $code." }
    Ok 'Installed for your Windows account'

    Show-Finish $asset.Version

    $exe = Join-Path $env:LOCALAPPDATA 'Programs\MovieMax\MovieMax.exe'
    if (Test-Path $exe) { Start-Process -FilePath $exe }
    else { Say '  Open MovieMax from the Start menu.'; Say }
  } catch {
    Clear-Row
    Say
    Write-Host -NoNewline '  '
    Paint ('X ' + $_.Exception.Message) 203 'Red' -Bold
    Say
    Say
  } finally {
    Set-Cursor $true
    Remove-Item -Recurse -Force -ErrorAction SilentlyContinue $tmp
  }
}
