# install.ps1 -- komorebi with i3 keybindings (AutoHotkey). Run from the repo folder:
#   powershell -ExecutionPolicy Bypass -File .\install.ps1
#
# 1. installs komorebi (asks once for admin approval: its MSI is all-users only)
#    and AutoHotkey v2 (per-user, no admin) with winget, if they are missing
# 2. copies komorebi.json and komorebi.bar.json to %USERPROFILE%  (existing files are backed up)
#    and komorebi.ahk and latex-input.ahk to %USERPROFILE%\komorebi-i3\
# 3. adds login shortcuts for komorebi and both scripts, then starts them
# 4. removes the i3 shortcuts an earlier PowerToys-based version added to Keyboard Manager
#
# Options: -SkipDependencies  don't run winget      -NoStart  don't start anything now

param([switch]$SkipDependencies, [switch]$NoStart)
$ErrorActionPreference = 'Stop'
$src       = Split-Path -Parent $MyInvocation.MyCommand.Path
$stamp     = Get-Date -Format 'yyyyMMdd-HHmmss'
$scriptDir = Join-Path $Env:USERPROFILE 'komorebi-i3'
$startup   = [Environment]::GetFolderPath('Startup')
$utf8      = New-Object System.Text.UTF8Encoding $false

function Refresh-Path {
    $Env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' +
                [Environment]::GetEnvironmentVariable('Path', 'User')
}

function Find-AutoHotkey {
    @("$Env:LOCALAPPDATA\Programs\AutoHotkey\v2\AutoHotkey64.exe",
      "$Env:ProgramFiles\AutoHotkey\v2\AutoHotkey64.exe") |
        Where-Object { Test-Path $_ } | Select-Object -First 1
}

# Back up a file before overwriting it, unless it is already identical to ours
# (so reinstalling never backs up our own copy, and uninstall restores your original).
function Backup($path, $ours = $null) {
    if (-not (Test-Path $path)) { return }
    if ($ours -and (Get-FileHash $path).Hash -eq (Get-FileHash $ours).Hash) { return }
    Copy-Item $path "$path.bak-$stamp"; Write-Host "  backup: $path.bak-$stamp"
}

function New-Shortcut($name, $target, $arguments) {
    $sh = (New-Object -ComObject WScript.Shell).CreateShortcut((Join-Path $startup $name))
    $sh.TargetPath = $target
    $sh.Arguments  = $arguments
    $sh.WorkingDirectory = $scriptDir
    $sh.Save()
    Write-Host "login shortcut: $name"
}

# Undo what the earlier PowerToys Keyboard Manager version installed.
function Remove-PowerToysI3Shortcuts {
    $kbm = Join-Path $Env:LOCALAPPDATA 'Microsoft\PowerToys\Keyboard Manager'
    $active = 'default'
    $settingsPath = Join-Path $kbm 'settings.json'
    if (Test-Path $settingsPath) {
        $s = Get-Content $settingsPath -Raw | ConvertFrom-Json
        if ($s.properties.activeConfiguration.value) { $active = $s.properties.activeConfiguration.value }
    }
    $cfgPath = Join-Path $kbm "$active.json"
    if (-not (Test-Path $cfgPath)) { return }
    $cfg = Get-Content $cfgPath -Raw | ConvertFrom-Json
    if (-not $cfg.remapShortcuts) { return }
    $all  = @($cfg.remapShortcuts.global | Where-Object { $_ })
    $kept = @($all | Where-Object {
        -not (($_.runProgramArgs -like '*komorebi-i3\i3.cmd*') -or
              ($_.originalKeys -eq '260;68'    -and $_.newRemapKeys -eq '17;27') -or
              ($_.originalKeys -eq '260;16;68' -and $_.newRemapKeys -eq '260;82'))
    })
    if ($kept.Count -eq $all.Count) { return }
    Backup $cfgPath
    $cfg.remapShortcuts.global = $kept
    [IO.File]::WriteAllText($cfgPath, ($cfg | ConvertTo-Json -Depth 10), $utf8)
    Write-Host "removed $($all.Count - $kept.Count) old i3 shortcuts from PowerToys Keyboard Manager (restart PowerToys)"
}

# ---------------------------------------------------------------- 1. dependencies
Refresh-Path
if (-not $SkipDependencies) {
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
        throw 'winget not found. Install "App Installer" from the Microsoft Store, or rerun with -SkipDependencies.'
    }
    $wg = @('--exact', '--accept-package-agreements', '--accept-source-agreements', '--disable-interactivity')
    if (-not (Get-Command komorebic.exe -ErrorAction SilentlyContinue)) {
        Write-Host 'installing komorebi (Windows will ask for admin approval)...'
        winget install --id LGUG2Z.komorebi @wg
    }
    if (-not (Find-AutoHotkey)) {
        Write-Host 'installing AutoHotkey v2 for this user...'
        winget install --id AutoHotkey.AutoHotkey --scope user @wg
    }
    Refresh-Path
}
$komorebic = (Get-Command komorebic.exe -ErrorAction SilentlyContinue).Source
$ahk = Find-AutoHotkey
if (-not $komorebic) { throw 'komorebic.exe not found on PATH. Install komorebi: winget install LGUG2Z.komorebi' }
if (-not $ahk)       { throw 'AutoHotkey v2 not found. Install it: winget install AutoHotkey.AutoHotkey --scope user' }
$komorebicQuiet = Join-Path (Split-Path $komorebic) 'komorebic-no-console.exe'
if (-not (Test-Path $komorebicQuiet)) { $komorebicQuiet = $komorebic }

# ---------------------------------------------------------------- 2. files
foreach ($f in 'komorebi.json', 'komorebi.bar.json') {
    $dst = Join-Path $Env:USERPROFILE $f
    Backup $dst (Join-Path $src $f)
    Copy-Item (Join-Path $src $f) $dst -Force
    Write-Host "copied $f -> $dst"
}
New-Item -ItemType Directory -Force $scriptDir | Out-Null
foreach ($f in 'komorebi.ahk', 'latex-input.ahk') {
    Copy-Item (Join-Path $src $f) $scriptDir -Force
    Write-Host "copied $f -> $scriptDir"
}
Remove-Item (Join-Path $scriptDir 'i3.cmd') -ErrorAction SilentlyContinue   # PowerToys version
try { & $komorebic fetch-asc 2>&1 | Out-Null; Write-Host 'fetched applications.json' }
catch { Write-Warning "komorebic fetch-asc failed: $_" }

# ---------------------------------------------------------------- 3. login shortcuts
$old = Join-Path $startup 'komorebi.lnk'                                      # PowerToys version
if ((Test-Path $old) -and ((New-Object -ComObject WScript.Shell).CreateShortcut($old).Arguments -like '*i3.cmd*')) {
    Remove-Item $old
}
New-Shortcut 'komorebi-i3 komorebi.lnk' $komorebicQuiet 'start --bar'
New-Shortcut 'komorebi-i3 keys.lnk'     $ahk "`"$scriptDir\komorebi.ahk`""
New-Shortcut 'komorebi-i3 latex.lnk'    $ahk "`"$scriptDir\latex-input.ahk`""

# ---------------------------------------------------------------- 4. PowerToys leftovers
Remove-PowerToysI3Shortcuts

# ---------------------------------------------------------------- start
if (-not $NoStart) {
    & $komorebicQuiet start --bar
    Start-Process $ahk "`"$scriptDir\komorebi.ahk`""
    Start-Process $ahk "`"$scriptDir\latex-input.ahk`""
    Write-Host 'started komorebi, komorebi.ahk and latex-input.ahk'
}
Write-Host 'Done. Uninstall with: powershell -ExecutionPolicy Bypass -File .\uninstall.ps1'
