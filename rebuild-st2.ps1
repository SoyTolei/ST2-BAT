# Regenera ST2-PS.bat desde ST2.ps1 (fuente de verdad).
# Uso: powershell -NoProfile -ExecutionPolicy Bypass -File .\rebuild-st2.ps1

$ErrorActionPreference = 'Stop'
$dir = $PSScriptRoot
if (-not $dir) { $dir = Split-Path -Parent $MyInvocation.MyCommand.Path }

$header = @'
<# :
@echo off
setlocal EnableExtensions
cd /d "%~dp0"
set "ST2SELF=%~f0"
set "PS=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
if not exist "%PS%" if exist "%SystemRoot%\SysWOW64\WindowsPowerShell\v1.0\powershell.exe" set "PS=%SystemRoot%\SysWOW64\WindowsPowerShell\v1.0\powershell.exe"
if not exist "%PS%" set "PS=powershell.exe"
start "ST2" "%PS%" -NoProfile -ExecutionPolicy Bypass -NoLogo -WindowStyle Hidden -Command "$script:ST2Self=$env:ST2SELF; if (-not $script:ST2Self) { exit 1 }; Invoke-Expression ([System.IO.File]::ReadAllText($script:ST2Self,[System.Text.Encoding]::UTF8))"
exit /b 0
#>
'@

$ps1Path = Join-Path $dir 'ST2.ps1'
$batPath = Join-Path $dir 'ST2-PS.bat'

if (-not (Test-Path -LiteralPath $ps1Path)) {
  throw "No se encontro ST2.ps1 en: $dir"
}

$ps1 = Get-Content -LiteralPath $ps1Path -Raw -Encoding UTF8

# Validar sintaxis ANTES de generar el BAT (un error de sintaxis llegaria roto a campo)
$tokens = $null
$parseErrors = $null
[void][System.Management.Automation.Language.Parser]::ParseInput($ps1, [ref]$tokens, [ref]$parseErrors)
if ($parseErrors -and $parseErrors.Count -gt 0) {
  foreach ($e in $parseErrors) {
    Write-Host ('  ST2.ps1 linea {0}: {1}' -f $e.Extent.StartLineNumber, $e.Message) -ForegroundColor Red
  }
  throw 'ST2.ps1 tiene errores de sintaxis. NO se regenero ST2-PS.bat.'
}

$ps1 = $ps1 -replace '^#Requires -Version 3\.0\r?\n', ''

$ver = $null
if ($ps1 -match "\`$script:ST2Version\s*=\s*'([^']+)'") { $ver = $Matches[1] }
if (-not $ver) { throw 'No se encontro $script:ST2Version en ST2.ps1. NO se regenero ST2-PS.bat.' }

# El BAT debe quedar siempre con CRLF (CMD), aunque este repo se haya bajado con saltos LF
$out = [regex]::Replace(($header + $ps1), '\r?\n', "`r`n")

$utf8NoBom = New-Object System.Text.UTF8Encoding $false
[System.IO.File]::WriteAllText($batPath, $out, $utf8NoBom)

# Verificar lo escrito: version coincide y el cuerpo es identico a la fuente
$written = [System.IO.File]::ReadAllText($batPath, [System.Text.Encoding]::UTF8)
$verBat = $null
if ($written -match "\`$script:ST2Version\s*=\s*'([^']+)'") { $verBat = $Matches[1] }
if ($verBat -ne $ver -or $written -ne $out) {
  throw "Verificacion fallida: el BAT escrito no coincide con ST2.ps1 (fuente=$ver bat=$verBat)."
}

Write-Host ("ST2-PS.bat regenerado OK" + $(if ($ver) { " (v$ver)" } else { '' })) -ForegroundColor Green
Write-Host $batPath -ForegroundColor DarkGray
