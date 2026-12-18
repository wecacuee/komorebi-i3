# uninstall.ps1 -- undo install.ps1. Run from the repo folder:
#   powershell -ExecutionPolicy Bypass -File .\uninstall.ps1
#
# Stops komorebi and the scripts, removes the login shortcuts and %USERPROFILE%\komorebi-i3,
# and puts back the komorebi.json / komorebi.bar.json you had before (or removes them).
# Also removes i3 shortcuts left in PowerToys Keyboard Manager by the earlier version.
#
# Options: -KeepConfig        leave komorebi.json, komorebi.bar.json and applications.json alone
#          -RemoveDependencies  also uninstall komorebi (asks for admin) and AutoHotkey

param([switch]$KeepConfig, [switch]$RemoveDependencies)
$ErrorActionPreference = 'Stop'
$scriptDir = Join-Path $Env:USERPROFILE 'komorebi-i3'
$startup   = [Environment]::GetFolderPath('Startup')
$stamp     = Get-Date -Format 'yyyyMMdd-HHmmss'
$utf8      = New-Object System.Text.UTF8Encoding $false

# ---------------------------------------------------------------- stop
Get-CimInstance Win32_Process -Filter "Name LIKE 'AutoHotkey%'" |
    Where-Object { $_.CommandLine -like '*komorebi-i3*' } |
    ForEach-Object { Stop-Process -Id $_.ProcessId -Force; Write-Host "stopped $($_.CommandLine)" }
if (Get-Command komorebic.exe -ErrorAction SilentlyContinue) {
    try { komorebic stop --bar 2>&1 | Out-Null; Write-Host 'stopped komorebi' } catch { }
}

# ---------------------------------------------------------------- shortcuts and scripts
Get-ChildItem $startup -Filter 'komorebi-i3 *.lnk' -ErrorAction SilentlyContinue |
    ForEach-Object { Remove-Item $_.FullName; Write-Host "removed $($_.Name)" }
$old = Join-Path $startup 'komorebi.lnk'                                      # PowerToys version
if ((Test-Path $old) -and ((New-Object -ComObject WScript.Shell).CreateShortcut($old).Arguments -like '*i3.cmd*')) {
    Remove-Item $old; Write-Host 'removed komorebi.lnk'
}
if (Test-Path $scriptDir) { Remove-Item $scriptDir -Recurse -Force; Write-Host "removed $scriptDir" }
Remove-Item (Join-Path $Env:TEMP 'komorebi-i3') -Recurse -Force -ErrorAction SilentlyContinue

# ---------------------------------------------------------------- komorebi config
if (-not $KeepConfig) {
    foreach ($f in 'komorebi.json', 'komorebi.bar.json') {
        $dst = Join-Path $Env:USERPROFILE $f
        $bak = Get-ChildItem $Env:USERPROFILE -Filter "$f.bak-*" -ErrorAction SilentlyContinue |
               Sort-Object Name | Select-Object -First 1      # oldest = yours from before the first install
        if ($bak) {
            Copy-Item $bak.FullName $dst -Force
            Write-Host "restored $f from $($bak.Name)"
        } elseif (Test-Path $dst) {
            Remove-Item $dst
            Write-Host "removed $dst"
        }
    }
    Remove-Item (Join-Path $Env:USERPROFILE 'applications.json') -ErrorAction SilentlyContinue
    Write-Host 'Backups (*.bak-*) in your profile folder were left in place.'
}

# ---------------------------------------------------------------- PowerToys leftovers
$kbm = Join-Path $Env:LOCALAPPDATA 'Microsoft\PowerToys\Keyboard Manager'
$active = 'default'
$settingsPath = Join-Path $kbm 'settings.json'
if (Test-Path $settingsPath) {
    $s = Get-Content $settingsPath -Raw | ConvertFrom-Json
    if ($s.properties.activeConfiguration.value) { $active = $s.properties.activeConfiguration.value }
}
$cfgPath = Join-Path $kbm "$active.json"
if (Test-Path $cfgPath) {
    $cfg = Get-Content $cfgPath -Raw | ConvertFrom-Json
    if ($cfg.remapShortcuts) {
        $all  = @($cfg.remapShortcuts.global | Where-Object { $_ })
        $kept = @($all | Where-Object {
            -not (($_.runProgramArgs -like '*komorebi-i3\i3.cmd*') -or
                  ($_.originalKeys -eq '260;68'    -and $_.newRemapKeys -eq '17;27') -or
                  ($_.originalKeys -eq '260;16;68' -and $_.newRemapKeys -eq '260;82'))
        })
        if ($kept.Count -ne $all.Count) {
            Copy-Item $cfgPath "$cfgPath.bak-$stamp"
            $cfg.remapShortcuts.global = $kept
            [IO.File]::WriteAllText($cfgPath, ($cfg | ConvertTo-Json -Depth 10), $utf8)
            Write-Host "removed $($all.Count - $kept.Count) i3 shortcuts from PowerToys Keyboard Manager (restart PowerToys)"
        }
    }
}

# ---------------------------------------------------------------- dependencies
if ($RemoveDependencies) {
    winget uninstall --id LGUG2Z.komorebi --exact --disable-interactivity
    winget uninstall --id AutoHotkey.AutoHotkey --exact --disable-interactivity
}
Write-Host 'Done.'
