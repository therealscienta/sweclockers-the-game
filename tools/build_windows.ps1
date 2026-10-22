<#
.SYNOPSIS
Builds the Windows exe of SweClockers: The Game on this machine. No checks, no tests.

.DESCRIPTION
Does what `tools/build.sh windows` does, without needing bash: stamps data/build_info.cfg,
assembles the game text, imports the project and exports the "Windows Desktop" preset to
build\windows\SweClockers_the_Game.exe (one file, the PCK is embedded).

It does not run tools/check_all.sh, the smoke tests or the web export, and it does not make a zip.
For a release (checks, both exports, zips, play tests) use tools/release.sh.

Needs: Godot 4.7.2.stable (the version pinned in project.godot) with its export templates,
and Python 3 (the game text is assembled by tools/check_strings.py; standard library only).
Details: docs/RELEASE.md, "Build the Windows exe on your own machine".

.PARAMETER Godot
Path to the Godot 4.7.2 executable. Default: the GODOT environment variable, then godot.exe on PATH.

.PARAMETER AnyVersion
Build with a Godot that is not the pinned version. The project must not be upgraded mid-project, so this is for a look, not for a build you hand out.

.PARAMETER SkipTemplateCheck
Do not look for the export templates before exporting (use it if you keep them somewhere this script does not look; Godot still fails clearly if they are missing).

.PARAMETER Run
Start the exe when the build is done.

.EXAMPLE
tools\build_windows.bat
tools\build_windows.bat -Godot "C:\Tools\Godot\Godot_v4.7.2-stable_win64.exe"
tools\build_windows.bat -Run
#>
[CmdletBinding()]
param(
    [string]$Godot = $env:GODOT,
    [switch]$AnyVersion,
    [switch]$SkipTemplateCheck,
    [switch]$Run
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 2.0

$Root = Split-Path -Parent $PSScriptRoot
$OutDir = Join-Path $Root 'build\windows'
$ExeName = 'SweClockers_the_Game.exe'
$Exe = Join-Path $OutDir $ExeName
$LogDir = Join-Path $Root 'build\logs'
$Preset = 'Windows Desktop'
$MinExeBytes = 60MB   # tools/pack_release.py: anything smaller does not have the PCK embedded
$Started = Get-Date

function Fail([string]$Message) {
    Write-Host ''
    Write-Host "ERROR: $Message" -ForegroundColor Red
    exit 1
}

function Step([string]$Message) {
    Write-Host ''
    Write-Host "== $Message" -ForegroundColor Cyan
}

function ConvertTo-Arg([string]$Arg) {
    if ($Arg -match '[\s"]') { return '"' + $Arg.Replace('"', '\"') + '"' }
    return $Arg
}

# Runs a program to the end with its output in build\logs\<name>.*; returns the exit code and what it printed.
function Invoke-Logged([string]$Name, [string]$File, [string[]]$ArgList) {
    New-Item -ItemType Directory -Force -Path $LogDir | Out-Null
    $out = Join-Path $LogDir "$Name.out.txt"
    $err = Join-Path $LogDir "$Name.err.txt"
    foreach ($f in @($out, $err)) { if (Test-Path -LiteralPath $f) { Remove-Item -LiteralPath $f -Force } }
    $argString = ($ArgList | ForEach-Object { ConvertTo-Arg $_ }) -join ' '
    $p = Start-Process -FilePath $File -ArgumentList $argString -WorkingDirectory $Root -NoNewWindow -Wait -PassThru `
        -RedirectStandardOutput $out -RedirectStandardError $err
    $text = ''
    foreach ($f in @($out, $err)) {
        if ((Test-Path -LiteralPath $f) -and (Get-Item -LiteralPath $f).Length -gt 0) { $text += (Get-Content -LiteralPath $f -Raw -Encoding UTF8) + "`n" }
    }
    $text = $text -replace '\x1b\[[0-9;]*m', ''   # Godot colours its progress lines
    return [pscustomobject]@{ Code = $p.ExitCode; Text = $text }
}

function Show-Tail([string]$Text, [int]$Lines) {
    $all = @($Text -split "`r?`n" | Where-Object { $_.Trim() -ne '' })
    $all | Select-Object -Last $Lines | ForEach-Object { Write-Host "   $_" }
}

function Show-Problems([string]$Text, [int]$Max) {
    $hits = @($Text -split "`r?`n" | Where-Object { $_ -cmatch '(^|\s)(ERROR|WARNING|SCRIPT ERROR|USER ERROR|Parse Error):' })
    $hits | Select-Object -First $Max | ForEach-Object { Write-Host "   $_" -ForegroundColor Yellow }
    if ($hits.Count -gt $Max) { Write-Host "   ... and $($hits.Count - $Max) more, see $LogDir" -ForegroundColor Yellow }
}

function Get-ConfigValue([string]$Path, [string]$Key) {
    $m = Select-String -LiteralPath $Path -Pattern ('^\s*' + [regex]::Escape($Key) + '="?([^"\r\n]*)"?\s*$') | Select-Object -First 1
    if ($m) { return $m.Matches[0].Groups[1].Value }
    return $null
}

# ---------------------------------------------------------------- Godot
Step 'Looking for Godot'
if ([string]::IsNullOrWhiteSpace($Godot)) {
    foreach ($name in @('godot', 'godot.exe', 'Godot_v4.7.2-stable_win64_console.exe', 'Godot_v4.7.2-stable_win64.exe')) {
        $cmd = Get-Command $name -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($cmd) { $Godot = $cmd.Source; break }
    }
}
if ([string]::IsNullOrWhiteSpace($Godot)) {
    Fail ("Godot was not found. Download Godot 4.7.2 (standard build, not .NET) from https://godotengine.org/ and either`n" +
        "       - pass its path:   tools\build_windows.bat -Godot `"C:\Tools\Godot\Godot_v4.7.2-stable_win64.exe`"`n" +
        "       - or set it once:  setx GODOT `"C:\Tools\Godot\Godot_v4.7.2-stable_win64.exe`"   (then open a new terminal)")
}
if (-not (Test-Path -LiteralPath $Godot -PathType Leaf)) {
    $cmd = Get-Command $Godot -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($cmd) { $Godot = $cmd.Source } else { Fail "Godot not found at '$Godot' (check -Godot or the GODOT environment variable)." }
}
$Godot = (Resolve-Path -LiteralPath $Godot).Path
Write-Host "   $Godot"

$pin = Get-ConfigValue (Join-Path $Root 'project.godot') 'engine_pin'
if (-not $pin) { Fail 'project.godot has no game/engine_pin, so the Godot version to build with is unknown.' }
$ver = Invoke-Logged 'godot-version' $Godot @('--version')
$verText = ($ver.Text -split "`r?`n" | Where-Object { $_.Trim() -ne '' } | Select-Object -First 1)
if (-not $verText) { Fail "'$Godot --version' printed nothing (exit code $($ver.Code)). Is it a Godot executable?" }
$verText = $verText.Trim()
Write-Host "   version $verText (the project pins $pin)"
if ($verText -ne $pin -and -not $verText.StartsWith("$pin.")) {
    if ($AnyVersion) {
        Write-Host "   NOTICE: not the pinned version; building anyway because of -AnyVersion." -ForegroundColor Yellow
    } else {
        Fail "This Godot is $verText, but the project is pinned to $pin and must not be upgraded mid-project. Use the pinned version, or -AnyVersion to build anyway."
    }
}

# ---------------------------------------------------------------- Export templates
if (-not $SkipTemplateCheck) {
    Step 'Checking the export templates'
    $templateFile = 'windows_release_x86_64.exe'
    $dirs = @()
    if ($env:APPDATA) { $dirs += (Join-Path $env:APPDATA "Godot\export_templates\$pin") }
    $dirs += (Join-Path (Split-Path -Parent $Godot) "editor_data\export_templates\$pin")   # Godot's self-contained mode
    $found = $dirs | Where-Object { Test-Path -LiteralPath (Join-Path $_ $templateFile) } | Select-Object -First 1
    if (-not $found) {
        Fail ("The Godot $pin export templates are not installed ($templateFile was not found in:`n       " + ($dirs -join "`n       ") + ").`n" +
            "       Install them once: open Godot, Editor > Manage Export Templates > Download and Install (needs the exact version $pin),`n" +
            "       or Install From File with Godot_v4.7.2-stable_export_templates.tpz from https://godotengine.org/.`n" +
            "       Then run this script again. (-SkipTemplateCheck skips this check if they are somewhere else.)")
    }
    Write-Host "   found in $found"
}

# ---------------------------------------------------------------- Python
Step 'Looking for Python 3'
$pyCandidates = @()
if ($env:PYTHON) { $pyCandidates += , ($env:PYTHON.Trim() -split '\s+') }   # PYTHON="py -3" is allowed
$pyCandidates += , @('py', '-3')
$pyCandidates += , @('python')
$pyCandidates += , @('python3')
$pyFile = $null
$pyPrefix = @()
foreach ($c in $pyCandidates) {
    $cmd = Get-Command $c[0] -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $cmd) { continue }
    $probe = Invoke-Logged 'python-version' $cmd.Source (@($c | Select-Object -Skip 1) + @('--version'))
    if ($probe.Code -eq 0 -and $probe.Text -match 'Python 3\.') {   # the Microsoft Store stub exits non-zero
        $pyFile = $cmd.Source
        $pyPrefix = @($c | Select-Object -Skip 1)
        Write-Host "   $($probe.Text.Trim()) ($pyFile)"
        break
    }
}
if (-not $pyFile) {
    Fail ("Python 3 was not found. The game text is assembled by tools\check_strings.py, which needs it.`n" +
        "       Install it from https://www.python.org/downloads/ (tick 'Add python.exe to PATH'),`n" +
        "       or point at it: set PYTHON=C:\path\to\python.exe")
}

# ---------------------------------------------------------------- Project files
Step 'Preparing the project'
$missing = @()
foreach ($dir in @('data', 'assets')) {
    Get-ChildItem -LiteralPath (Join-Path $Root $dir) -Recurse -File -Filter '*.csv' | ForEach-Object {
        if (-not (Test-Path -LiteralPath ($_.FullName + '.import'))) { $missing += $_.FullName.Substring($Root.Length + 1) }
    }
}
if ($missing.Count -gt 0) {
    Fail ("These CSV files have no .import stub (Godot would import them as translations):`n       " + ($missing -join "`n       ") +
        "`n       Add the stub described in docs/GDD-tech.md (a file <name>.csv.import containing importer=`"keep`").")
}

New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$utf8 = New-Object System.Text.UTF8Encoding($false)
[System.IO.File]::WriteAllText((Join-Path $Root 'build\.gdignore'), '', $utf8)   # keeps the editor and the exporter out of build\

# The version stamp (Game.version_string): the commit and date of this build, in a git-ignored file the preset includes.
$commit = 'unknown'
$dirty = 'false'
$git = Get-Command git -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
if ($git) {
    $g = Invoke-Logged 'git-commit' $git.Source @('-C', $Root, 'rev-parse', '--short=7', 'HEAD')
    if ($g.Code -eq 0 -and $g.Text.Trim() -match '^[0-9a-f]{7,40}$') {
        $commit = $g.Text.Trim()
        $s = Invoke-Logged 'git-status' $git.Source @('-C', $Root, 'status', '--porcelain')
        if ($s.Code -eq 0 -and $s.Text.Trim() -ne '') { $dirty = 'true' }
    }
}
$date = (Get-Date).ToUniversalTime().ToString('yyyy-MM-dd')
[System.IO.File]::WriteAllText((Join-Path $Root 'data\build_info.cfg'), "[build]`ncommit=`"$commit`"`ndate=`"$date`"`ndirty=$dirty`n", $utf8)
$version = Get-ConfigValue (Join-Path $Root 'project.godot') 'config/version'
Write-Host "   version $version, commit $commit, $date$(if ($dirty -eq 'true') { ', with uncommitted changes' })"

# The game text is assembled from locale\sections\ (the checker fails on any bad row); Godot imports the result.
$env:PYTHONUTF8 = '1'   # the checker prints Swedish text; Windows' default code page would garble it in the log
$asm = Invoke-Logged 'assemble-strings' $pyFile ($pyPrefix + @('tools/check_strings.py', '--assemble'))
if ($asm.Code -ne 0) {
    $asm.Text -split "`r?`n" | Where-Object { $_.Trim() -ne '' -and $_ -notmatch ': CHECK: ' } | ForEach-Object { Write-Host "   $_" }
    Fail 'tools\check_strings.py found a problem in the game text (above), so locale\strings.csv was not assembled.'
}
Write-Host ('   ' + (@($asm.Text -split "`r?`n" | Where-Object { $_.Trim() -ne '' }) | Select-Object -Last 1))

# ---------------------------------------------------------------- Import
Step 'Importing the project (the first build is the slowest)'
# A fresh clone logs harmless errors on the first import (the theme needs the font that is still importing),
# so import once quietly, then again to surface real problems.
$null = Invoke-Logged 'import-1' $Godot @('--headless', '--path', $Root, '--import')
$imp = Invoke-Logged 'import-2' $Godot @('--headless', '--path', $Root, '--import')
Show-Problems $imp.Text 10
if ($imp.Code -ne 0) {
    Show-Tail $imp.Text 30
    Fail "The Godot import failed (exit code $($imp.Code)). The full log is in $(Join-Path $LogDir 'import-2.out.txt')"
}

# ---------------------------------------------------------------- Export
Step "Exporting '$Preset' to build\windows\$ExeName"
if (Test-Path -LiteralPath $Exe) {
    try { Remove-Item -LiteralPath $Exe -Force }
    catch { Fail "Could not replace $Exe. Is the game still running? Close it and try again." }
}
$exp = Invoke-Logged 'export-windows' $Godot @('--headless', '--path', $Root, '--export-release', $Preset, $Exe)
Show-Problems $exp.Text 10
if ($exp.Code -ne 0 -or -not (Test-Path -LiteralPath $Exe)) {
    Show-Tail $exp.Text 30
    if ($exp.Text -match '(?i)no export template|template.*not found|not found.*template') {
        Fail ("The export failed because of the export templates (above). Install the Godot $pin templates in Godot: Editor > Manage Export Templates.`n" +
            "       The full log is in $(Join-Path $LogDir 'export-windows.out.txt')")
    }
    Fail "The export failed (exit code $($exp.Code)). The full log is in $(Join-Path $LogDir 'export-windows.out.txt')"
}
$size = (Get-Item -LiteralPath $Exe).Length
if ($size -lt $MinExeBytes) {
    Fail ("$ExeName is only $([math]::Round($size / 1MB, 1)) MB, so the game data is not embedded in it. Look at the export log in $(Join-Path $LogDir 'export-windows.out.txt')")
}

# Godot exports without the icon and file properties when rcedit is not set in its editor settings; say so rather than fail.
$settings = @()
if ($env:APPDATA -and (Test-Path -LiteralPath (Join-Path $env:APPDATA 'Godot'))) { $settings += Get-ChildItem -LiteralPath (Join-Path $env:APPDATA 'Godot') -Filter 'editor_settings-4*.tres' -ErrorAction SilentlyContinue }
$rcedit = $false
foreach ($s in $settings) { if (Select-String -LiteralPath $s.FullName -Pattern 'export/windows/rcedit\s*=\s*"[^"]+"' -Quiet) { $rcedit = $true } }
if (-not $rcedit) {
    Write-Host ''
    Write-Host 'NOTICE: rcedit is not set in the Godot editor settings, so the exe has Godot''s stock icon and file properties.' -ForegroundColor Yellow
    Write-Host '        It plays the same. To set them: docs\RELEASE.md, "Exe icon and file properties".' -ForegroundColor Yellow
}

# ---------------------------------------------------------------- Done
$hash = (Get-FileHash -LiteralPath $Exe -Algorithm SHA256).Hash.ToLower()
$elapsed = (Get-Date) - $Started
Write-Host ''
Write-Host "Build done in $([math]::Floor($elapsed.TotalMinutes)) min $($elapsed.Seconds) s (no checks or tests were run)." -ForegroundColor Green
Write-Host "   $Exe"
Write-Host "   $([math]::Round($size / 1MB, 1)) MB, v$version ($commit), sha256 $hash"

if ($Run) {
    Write-Host 'Starting the game.'
    Start-Process -FilePath $Exe -WorkingDirectory $OutDir
}
