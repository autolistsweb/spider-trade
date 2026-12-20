@echo off
setlocal
title Spider Trade
echo Spider Trade installs Gold, Oil, and Currencies.
echo Each one is downloaded from its finished GitHub branch.
echo.
set "SRC=%~f0"
set "PS1=%TEMP%\spider-trade-setup.ps1"
powershell -NoProfile -ExecutionPolicy Bypass -EncodedCommand JABiACAAPQAgAEcAZQB0AC0AQwBvAG4AdABlAG4AdAAgAC0ATABpAHQAZQByAGEAbABQAGEAdABoACAAJABlAG4AdgA6AFMAUgBDACAALQBSAGEAdwAKACQAbQBhAHIAawBlAHIAIAA9ACAAIgAjACMAIwAgAFAATwBXAEUAUgBTAEgARQBMAEwAIgAKACQAaQAgAD0AIAAkAGIALgBJAG4AZABlAHgATwBmACgAJABtAGEAcgBrAGUAcgApAAoAaQBmACAAKAAkAGkAIAAtAGwAdAAgADAAKQAgAHsAIABXAHIAaQB0AGUALQBFAHIAcgBvAHIAIAAiAFQAaABpAHMAIABzAGUAdAB1AHAALgBiAGEAdAAgAGkAcwAgAGQAYQBtAGEAZwBlAGQALgAiADsAIABlAHgAaQB0ACAAMQAgAH0ACgAkAGMAbwBkAGUAIAA9ACAAJABiAC4AUwB1AGIAcwB0AHIAaQBuAGcAKAAkAGkAIAArACAAJABtAGEAcgBrAGUAcgAuAEwAZQBuAGcAdABoACkALgBUAHIAaQBtAFMAdABhAHIAdAAoAFsAYwBoAGEAcgBdADEAMwAsACAAWwBjAGgAYQByAF0AMQAwACkACgBTAGUAdAAtAEMAbwBuAHQAZQBuAHQAIAAtAEwAaQB0AGUAcgBhAGwAUABhAHQAaAAgACQAZQBuAHYAOgBQAFMAMQAgAC0AVgBhAGwAdQBlACAAJABjAG8AZABlACAALQBFAG4AYwBvAGQAaQBuAGcAIABVAFQARgA4AAoA
if errorlevel 1 goto :fail
powershell -NoProfile -ExecutionPolicy Bypass -File "%PS1%"
set "RC=%ERRORLEVEL%"
echo.
pause
exit /b %RC%
:fail
echo.
echo Could not read this setup file.
pause
exit /b 1
### POWERSHELL
$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"

$Owner = "autolistsweb"
$Root = Join-Path $env:LOCALAPPDATA "SpiderTrade"
$Headers = @{ "User-Agent" = "spider-trade-setup"; "Accept" = "application/vnd.github+json" }

function Say([string]$Message) {
  Write-Host $Message
}

$books = @(
  @{ Repo = "grok-gold"; Title = "Gold"; Port = "8080" },
  @{ Repo = "grok-oil"; Title = "Oil"; Port = "8082" },
  @{ Repo = "grok-currency"; Title = "Currencies"; Port = "8084" }
)

Say "Install folder: $Root"
Say ""

$script:NodeHome = ""
$nodeCmd = Get-Command node -ErrorAction SilentlyContinue
if ($nodeCmd) {
  Say "Using Node.js at $($nodeCmd.Source)"
} else {
  Say "Node.js is not installed. Downloading the Windows LTS build into the Spider Trade folder."
  $index = Invoke-RestMethod -Headers @{ "User-Agent" = "spider-trade-setup" } -Uri "https://nodejs.org/dist/index.json"
  $lts = $index | Where-Object { $_.lts -and $_.version -like "v22.*" } | Select-Object -First 1
  if (-not $lts) { $lts = $index | Where-Object { $_.lts } | Select-Object -First 1 }
  $ver = [string]$lts.version
  $zipName = "node-$ver-win-x64.zip"
  $zipPath = Join-Path $Root $zipName
  $nodeUrl = "https://nodejs.org/dist/$ver/$zipName"
  Say "Downloading $nodeUrl"
  New-Item -ItemType Directory -Force -Path $Root | Out-Null
  Invoke-WebRequest -Headers @{ "User-Agent" = "spider-trade-setup" } -Uri $nodeUrl -OutFile $zipPath -UseBasicParsing
  Expand-Archive -LiteralPath $zipPath -DestinationPath $Root -Force
  $extracted = Join-Path $Root "node-$ver-win-x64"
  $script:NodeHome = Join-Path $Root "node"
  if (Test-Path -LiteralPath $script:NodeHome) { Remove-Item -LiteralPath $script:NodeHome -Recurse -Force }
  Rename-Item -LiteralPath $extracted -NewName "node"
  $env:Path = $script:NodeHome + ";" + $env:Path
  Say "Node.js $ver is ready."
}

$nodeLine = ""
if ($script:NodeHome) { $nodeLine = 'set "PATH=' + $script:NodeHome + ';%PATH%"' }

foreach ($book in $books) {
  $repo = [string]$book.Repo
  $title = [string]$book.Title
  $port = [string]$book.Port
  $stage = Join-Path $Root $repo
  $url = "https://github.com/$Owner/$repo/archive/refs/heads/main.zip"
  Say ""
  Say "Downloading $title from $url"
  if (Test-Path -LiteralPath $stage) { Remove-Item -LiteralPath $stage -Recurse -Force }
  New-Item -ItemType Directory -Force -Path $stage | Out-Null
  $zip = Join-Path $stage "main.zip"
  Invoke-WebRequest -Headers $Headers -Uri $url -OutFile $zip -UseBasicParsing
  Expand-Archive -LiteralPath $zip -DestinationPath $stage -Force

  $candidates = @(Get-ChildItem -LiteralPath $stage -Recurse -Filter package.json -File | Where-Object { $_.FullName -notmatch "\\node_modules\\" })
  $best = $null
  foreach ($candidate in $candidates) {
    $bridge = Join-Path $candidate.DirectoryName "public\bridge\hive-link.mjs"
    if (Test-Path -LiteralPath $bridge) { $best = $candidate; break }
  }
  if (-not $best) {
    Say "$title downloaded, but it does not contain the Spider Trade app."
    Say "Saved at $stage"
    exit 1
  }
  $App = $best.DirectoryName
  Say "App folder: $App"

  Say "Installing packages. This can take a few minutes."
  Push-Location -LiteralPath $App
  & npm ci --no-audit --no-fund
  if ($LASTEXITCODE -ne 0) {
    Say "Lockfile install failed. Installing from package.json instead."
    & npm install --no-audit --no-fund
  }
  if ($LASTEXITCODE -ne 0) {
    Say "npm install failed for $title. Left at $App"
    Pop-Location
    exit 1
  }
  Pop-Location

  $copied = 0
  $ea = Get-ChildItem -LiteralPath $App -Recurse -Filter SwarmController.mq4 -File | Select-Object -First 1
  $termRoot = Join-Path $env:APPDATA "MetaQuotes\Terminal"
  $eaName = "SwarmController-$title.mq4"
  if ($ea -and (Test-Path -LiteralPath $termRoot)) {
    Get-ChildItem -LiteralPath $termRoot -Directory | ForEach-Object {
      $experts = Join-Path $_.FullName "MQL4\Experts"
      if (Test-Path -LiteralPath $experts) {
        Copy-Item -LiteralPath $ea.FullName -Destination (Join-Path $experts $eaName) -Force
        $copied += 1
        Say "Copied $eaName into $experts"
      }
    }
  }
  if ($copied -eq 0) {
    Say "MetaTrader 4 data was not found for $title. After MT4 is installed, run this setup again."
  }

  $start = Join-Path $Root ("start-" + $repo + ".bat")
  $startBody = @'
@echo off
__NODE__
set "VITE_AUTH_ENABLED=false"
start "Hive linker __TITLE__" /D "__APP__" cmd /k node public\bridge\hive-link.mjs
start "Spider Trade __TITLE__" /D "__APP__" cmd /k "set VITE_AUTH_ENABLED=false&& node scripts\with-app-env.mjs vite dev --host 127.0.0.1 --port __PORT__ --strictPort"
echo Waiting for the desk...
set /a n=0
:wait
set /a n+=1
if %n% GTR 90 goto open
powershell -NoProfile -Command "try { (Invoke-WebRequest -UseBasicParsing http://127.0.0.1:__PORT__/ -TimeoutSec 2) | Out-Null; exit 0 } catch { exit 1 }"
if errorlevel 1 (
  timeout /t 2 >nul
  goto wait
)
:open
start "Spider Trade __TITLE__" powershell -NoProfile -STA -ExecutionPolicy Bypass -File "__APP__\public\bridge\desk-window.ps1"
'@
  $startBody = $startBody.Replace("__APP__", $App).Replace("__NODE__", $nodeLine).Replace("__TITLE__", $title).Replace("__PORT__", $port)
  Set-Content -LiteralPath $start -Value $startBody -Encoding ASCII

  $desktop = [Environment]::GetFolderPath("Desktop")
  $shortcut = Join-Path $desktop ("Spider Trade " + $title + ".lnk")
  $shell = New-Object -ComObject WScript.Shell
  $link = $shell.CreateShortcut($shortcut)
  $link.TargetPath = $start
  $link.WorkingDirectory = $Root
  $link.WindowStyle = 1
  $link.Description = "Start Spider Trade $title"
  $link.Save()
  Say "Desktop icon: $shortcut"
  Say "$title desk: http://127.0.0.1:$port/"
}

Say ""
Say "Installed."
Say "Gold is http://127.0.0.1:8080/"
Say "Oil is http://127.0.0.1:8082/"
Say "Currencies are http://127.0.0.1:8084/"
Say "Open one desktop icon. Logins stay on this machine."
Say "The EA is still the only program that can send an order."
exit 0
