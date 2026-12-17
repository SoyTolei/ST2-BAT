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
#><#
.SYNOPSIS
  Soluciones Tecnologicas Bejerman - herramienta TEC (PowerShell)

.NOTES
  Compatible con Windows 7 SP1 / Server 2008 R2 en adelante.
  Requiere Windows PowerShell 3.0+ (en Windows 7 instale WMF 5.1).
  Fuente de verdad: ST2.ps1. Entregable embebido: ST2-PS.bat.
  Version: ver $script:ST2Version
#>

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Continue'
if (-not (Get-Variable -Name ST2Self -Scope Script -ErrorAction SilentlyContinue)) {
  $script:ST2Self = $null
}

function Test-ST2PowerShellVersion {
  $major = 0
  try { $major = [int]$PSVersionTable.PSVersion.Major } catch { }
  if ($major -ge 3) { return }
  try {
    Initialize-ST2ConsoleWinType
    $hwnd = [ST2ConsoleWin]::GetConsoleWindow()
    if ($hwnd -ne [IntPtr]::Zero) {
      [ST2ConsoleWin]::ShowWindow($hwnd, [ST2ConsoleWin]::SW_SHOW) | Out-Null
    }
  } catch { }
  Write-Host ''
  Write-Host 'ST2 requiere Windows PowerShell 3.0 o superior.' -ForegroundColor Yellow
  Write-Host 'Windows 7 / Server 2008 R2: instale WMF 5.1 (Windows Management Framework).' -ForegroundColor Yellow
  Write-Host 'Windows 8 / Server 2012 y posteriores ya lo incluyen.' -ForegroundColor DarkGray
  Write-Host ''
  try { Read-Host 'ENTER' | Out-Null } catch { }
  exit 1
}

function Get-ST2WinDir {
  if ($env:WINDIR) { return $env:WINDIR.TrimEnd('\') }
  return 'C:\Windows'
}

function Get-ST2OsBuild {
  try {
    $v = [Environment]::OSVersion.Version
    return ([int]$v.Build)
  } catch {
    return 0
  }
}

#region Elevacion y consola
function Initialize-ST2ConsoleWinType {
  if ('ST2ConsoleWin' -as [type]) { return }
  Add-Type @'
using System;
using System.Runtime.InteropServices;
public class ST2ConsoleWin {
  [DllImport("kernel32.dll")] public static extern IntPtr GetConsoleWindow();
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);
  [DllImport("user32.dll")] public static extern bool MoveWindow(IntPtr hWnd, int X, int Y, int nWidth, int nHeight, bool bRepaint);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr hWnd, out RECT lpRect);
  [DllImport("user32.dll")] public static extern bool SystemParametersInfo(uint uiAction, uint uiParam, ref RECT pvParam, uint fWinIni);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr hWnd);
  [StructLayout(LayoutKind.Sequential)]
  public struct RECT { public int Left; public int Top; public int Right; public int Bottom; }
  public const int SW_HIDE = 0;
  public const int SW_SHOW = 5;
  public const uint SPI_GETWORKAREA = 0x0030;
}
'@
}

function Set-AccessConsoleSize {
  param(
    [int]$WantW = 58,
    [int]$WantH = 10
  )

  # Buffer = ventana exacta (sin scrollbar). Primero achicar ventana, despues buffer.
  try {
    $ui = $host.UI.RawUI
    $buf = $ui.BufferSize
    $win = $ui.WindowSize

    $tmpW = [Math]::Min($WantW, [Math]::Max(1, $buf.Width))
    $tmpH = [Math]::Min($WantH, [Math]::Max(1, $buf.Height))
    if ($win.Width -ne $tmpW -or $win.Height -ne $tmpH) {
      $win.Width = $tmpW
      $win.Height = $tmpH
      $ui.WindowSize = $win
    }

    $buf = $ui.BufferSize
    if ($buf.Width -ne $WantW -or $buf.Height -ne $WantH) {
      $buf.Width = $WantW
      $buf.Height = $WantH
      $ui.BufferSize = $buf
    }

    $win = $ui.WindowSize
    if ($win.Width -ne $WantW -or $win.Height -ne $WantH) {
      $win.Width = $WantW
      $win.Height = $WantH
      $ui.WindowSize = $win
    }
  } catch { }
}

function Move-ST2ConsoleToCenter {
  try {
    Initialize-ST2ConsoleWinType
    $hwnd = [ST2ConsoleWin]::GetConsoleWindow()
    if ($hwnd -eq [IntPtr]::Zero) { return }

    $rect = New-Object ST2ConsoleWin+RECT
    if (-not [ST2ConsoleWin]::GetWindowRect($hwnd, [ref]$rect)) { return }

    $work = New-Object ST2ConsoleWin+RECT
    if (-not [ST2ConsoleWin]::SystemParametersInfo([ST2ConsoleWin]::SPI_GETWORKAREA, 0, [ref]$work, 0)) { return }

    $w = $rect.Right - $rect.Left
    $h = $rect.Bottom - $rect.Top
    if ($w -le 0 -or $h -le 0) { return }

    $areaW = $work.Right - $work.Left
    $areaH = $work.Bottom - $work.Top
    # Centro optico un poco mas arriba (si no, la ventana "cae" hacia la barra)
    $x = $work.Left + [Math]::Max(0, [int](($areaW - $w) / 2))
    $y = $work.Top + [Math]::Max(0, [int](($areaH - $h) * 0.38))

    [ST2ConsoleWin]::MoveWindow($hwnd, $x, $y, $w, $h, $true) | Out-Null
    [ST2ConsoleWin]::SetForegroundWindow($hwnd) | Out-Null
  } catch { }
}

function Move-AccessConsoleToCenter {
  Move-ST2ConsoleToCenter
}

function Initialize-AccessConsole {
  param(
    [int]$WantW = 58,
    [int]$WantH = 10
  )

  $script:AccessConsoleWidth = $WantW

  # Queda OCULTA hasta que Show-AccessScreen dibuje todo
  try {
    Initialize-ST2ConsoleWinType
    $hwnd = [ST2ConsoleWin]::GetConsoleWindow()
    if ($hwnd -ne [IntPtr]::Zero) {
      [ST2ConsoleWin]::ShowWindow($hwnd, [ST2ConsoleWin]::SW_HIDE) | Out-Null
    }
  } catch { }

  try {
    $host.UI.RawUI.WindowTitle = 'ST2 - Acceso'
    $host.UI.RawUI.BackgroundColor = 'Black'
    $host.UI.RawUI.ForegroundColor = 'White'
  } catch { }

  Set-AccessConsoleSize -WantW $WantW -WantH $WantH
  Move-ST2ConsoleToCenter
}

function Show-ST2Console {
  try {
    Initialize-ST2ConsoleWinType
    $hwnd = [ST2ConsoleWin]::GetConsoleWindow()
    if ($hwnd -eq [IntPtr]::Zero) { return }
    Move-ST2ConsoleToCenter
    [ST2ConsoleWin]::ShowWindow($hwnd, [ST2ConsoleWin]::SW_SHOW) | Out-Null
    [ST2ConsoleWin]::SetForegroundWindow($hwnd) | Out-Null
  } catch { }
}

function Show-AccessScreen {
  param(
    [string[]]$ExtraLines = @(),
    [string[]]$ExtraColors = @(),
    [switch]$PromptForKey,
    [switch]$Denied
  )

  if ($Denied) {
    $body = @(
      @{ Text = 'Suite ST2 - Soluciones Tecnologicas para Bejerman SQL'; Color = 'Cyan' }
      @{ Text = 'Acceso denegado.'; Color = 'Red' }
    )
  } else {
    $body = @(
      @{ Text = 'Suite ST2 - Soluciones Tecnologicas para Bejerman SQL'; Color = 'Cyan' }
      @{ Text = 'Acceso restringido. Ingrese la contrasena.'; Color = 'Yellow' }
    )
    for ($i = 0; $i -lt $ExtraLines.Count; $i++) {
      $color = if ($i -lt $ExtraColors.Count -and $ExtraColors[$i]) { $ExtraColors[$i] } else { 'Red' }
      $body += @{ Text = $ExtraLines[$i]; Color = $color }
    }
  }

  $cols = 58
  $rows = 10
  $innerW = 0
  foreach ($row in $body) {
    if ($row.Text -and $row.Text.Length -gt $innerW) { $innerW = $row.Text.Length }
  }
  if ($innerW -lt 40) { $innerW = 40 }
  if ($innerW -gt ($cols - 4)) { $innerW = $cols - 4 }
  $frameW = $innerW + 2

  $firstShow = -not $script:AccessConsoleReady
  if ($firstShow) {
    Initialize-AccessConsole -WantW $cols -WantH $rows
    $script:AccessConsoleReady = $true
  }

  $left = [Math]::Max(1, [int](($cols - $frameW) / 2))
  $pad = ' ' * $left
  $rule = $pad + ('=' * $frameW)
  $soft = $pad + ('-' * $frameW)

  # Dibujar oculto la primera vez (evita pantallazos vacios)
  try {
    Clear-Host
    $host.UI.RawUI.CursorPosition = @{ X = 0; Y = 0 }
  } catch { }

  Write-Host $rule -ForegroundColor DarkCyan
  Write-Host ''
  foreach ($row in $body) {
    $linePad = $left + [Math]::Max(0, [int](($frameW - $row.Text.Length) / 2))
    Write-Host ((' ' * $linePad) + $row.Text) -ForegroundColor $row.Color
  }

  if ($PromptForKey) {
    Write-Host ''
    Write-Host $soft -ForegroundColor DarkGray
    $label = 'Clave: '
    $linePad = $left + [Math]::Max(0, [int](($frameW - $label.Length) / 2))
    Write-Host -NoNewline ((' ' * $linePad) + $label)
    if ($firstShow) { Show-ST2Console }
    return Read-Host -AsSecureString
  }

  Write-Host ''
  Write-Host $rule -ForegroundColor DarkCyan
  if ($firstShow) { Show-ST2Console }
  return $null
}

function Test-ST2Password {
  param([Security.SecureString]$SecureInput)

  $expectedHash = 'a391382e4e470001b1afd868105cd91086ea35e8e3968119e4f2458bc51466fc'
  $bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($SecureInput)
  try {
    $plain = [Runtime.InteropServices.Marshal]::PtrToStringAuto($bstr)
  } finally {
    [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr)
  }

  $bytes = [Text.Encoding]::UTF8.GetBytes($plain)
  $sha = [System.Security.Cryptography.SHA256]::Create()
  try {
    $hash = $sha.ComputeHash($bytes)
  } finally {
    $sha.Dispose()
  }
  $hex = -join ($hash | ForEach-Object { $_.ToString('x2') })
  return ($hex -ceq $expectedHash)
}

function Request-ST2Access {
  param([int]$MaxAttempts = 3)

  if ($env:ST2_AUTH_OK -eq '1') { return }

  # Precargar Win32 oculto (evita delay/flash en el primer Show)
  try { Initialize-ST2ConsoleWinType } catch { }

  for ($attempt = 1; $attempt -le $MaxAttempts; $attempt++) {
    $extra = @()
    $colors = @()
    if ($attempt -gt 1) {
      $extra = @('Clave incorrecta.', ("Intento {0} de {1}." -f ($attempt - 1), $MaxAttempts))
      $colors = @('Red', 'DarkGray')
    }

    $secureInput = Show-AccessScreen -ExtraLines $extra -ExtraColors $colors -PromptForKey
    if (Test-ST2Password -SecureInput $secureInput) {
      $env:ST2_AUTH_OK = '1'
      return
    }

    if ($attempt -lt $MaxAttempts) { Start-Sleep -Seconds 1 }
  }

  Show-AccessScreen -Denied
  Start-Sleep -Seconds 2
  exit 1
}

function Test-IsAdministrator {
  $id = [Security.Principal.WindowsIdentity]::GetCurrent()
  $p = New-Object Security.Principal.WindowsPrincipal($id)
  return $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Test-ST2Win32Helper {
  # El helper Win32 (Add-Type) maneja mostrar/ocultar/centrar. Si no compila (modo restringido, antivirus),
  # la ventana oculta no se podria mostrar nunca: mejor avisar que quedar colgado invisible.
  try {
    Initialize-ST2ConsoleWinType
    return [bool]('ST2ConsoleWin' -as [type])
  } catch {
    return $false
  }
}

function Show-ST2Fatal {
  # Error de arranque (ventana oculta): mostrar la consola y el mensaje; si no se puede, MessageBox.
  param([string]$Message)
  $shown = $false
  try {
    if (Test-ST2Win32Helper) {
      $hwnd = [ST2ConsoleWin]::GetConsoleWindow()
      if ($hwnd -ne [IntPtr]::Zero) {
        [void][ST2ConsoleWin]::ShowWindow($hwnd, [ST2ConsoleWin]::SW_SHOW)
        $shown = $true
      }
    }
  } catch { }
  if ($shown) {
    Write-Host ''
    Write-Host ('ST2: ' + $Message) -ForegroundColor Red
    Write-Host ''
    try { Read-Host 'ENTER para cerrar' | Out-Null } catch { }
  } else {
    try {
      Add-Type -AssemblyName System.Windows.Forms
      [void][System.Windows.Forms.MessageBox]::Show($Message, 'ST2')
    } catch { }
  }
}

function Test-ST2UseConhost {
  # WT_SESSION = hay Windows Terminal. Como terminal predeterminada rompe ocultar/mover/centrar la ventana.
  # Solo en ese caso se usa conhost clasico; en el resto de los SO no cambia nada.
  if (-not $env:WT_SESSION) { return $false }
  return (Test-Path -LiteralPath (Join-Path (Get-ST2WinDir) 'System32\conhost.exe'))
}

function New-ST2EncodedBoot {
  # Comando (-EncodedCommand) que lee el script y lo ejecuta.
  # IMPORTANTE: solo la CARGA va dentro de try/catch. Un try/catch alrededor de la ejecucion abortaria
  # toda la sesion ante cualquier error de una rutina (hoy esos errores se muestran y se sigue).
  param(
    [Parameter(Mandatory)][string]$Self,
    [string]$Run = '',
    [bool]$DeleteRun = $false,
    [string[]]$EnvSet = @(),
    [int]$Depth = 0
  )
  if (-not $Run) { $Run = $Self }
  $envLines = ''
  foreach ($n in $EnvSet) { $envLines += ('  $env:{0} = ''1''{1}' -f $n, [Environment]::NewLine) }
  # Profundidad de relanzamientos (conhost / elevacion): corta cualquier bucle (ver Test-ST2RelaunchLoop)
  $envLines += ('  $env:ST2_DEPTH = ''{0}''{1}' -f $Depth, [Environment]::NewLine)

  $tpl = @'
try {
__ENV__  $script:ST2Self = '__SELF__'
  $txt = [System.IO.File]::ReadAllText('__RUN__', [System.Text.Encoding]::UTF8)
  if ('__DEL__' -eq '1') { try { Remove-Item -LiteralPath '__RUN__' -Force } catch { } }
} catch {
  try {
    Add-Type -Name W -Namespace ST2Boot -MemberDefinition '[DllImport("kernel32.dll")] public static extern IntPtr GetConsoleWindow(); [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int n);'
    [void][ST2Boot.W]::ShowWindow([ST2Boot.W]::GetConsoleWindow(), 5)
  } catch { }
  Write-Host ''
  Write-Host ('ST2: no se pudo iniciar: ' + $_.Exception.Message) -ForegroundColor Red
  try { Read-Host 'ENTER' | Out-Null } catch { }
  exit 1
}
Invoke-Expression $txt
'@
  $boot = $tpl.Replace('__ENV__', $envLines).Replace('__SELF__', $Self.Replace("'", "''")).Replace('__RUN__', $Run.Replace("'", "''")).Replace('__DEL__', $(if ($DeleteRun) { '1' } else { '0' }))
  return [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($boot))
}

function Get-ST2RelaunchDepth {
  $d = 0
  try { $d = [int]$env:ST2_DEPTH } catch { $d = 0 }
  return $d
}

function Test-ST2RelaunchLoop {
  # Camino normal: BAT (0) -> conhost (1) -> elevado (2). Si se llega a 3 o mas, hay un bucle de relanzamientos
  # (por ejemplo el proceso elevado no queda como administrador y vuelve a relanzarse sin parar).
  return ((Get-ST2RelaunchDepth) -ge 3)
}

function Restart-ST2InConhost {
  # Si corre dentro de Windows Terminal, relanzar en conhost clasico (una sola vez). Ante cualquier duda, seguir como esta.
  if ($env:ST2_CONHOST -eq '1') { return }
  if (-not (Test-ST2UseConhost)) { return }
  if (-not $script:ST2Self -or -not (Test-Path -LiteralPath $script:ST2Self)) { return }
  $psExe = Join-Path $PSHOME 'powershell.exe'
  if (-not (Test-Path -LiteralPath $psExe)) { return }
  try {
    $enc = New-ST2EncodedBoot -Self $script:ST2Self -EnvSet @('ST2_CONHOST') -Depth ((Get-ST2RelaunchDepth) + 1)
    $conhost = Join-Path (Get-ST2WinDir) 'System32\conhost.exe'
    $conArgs = '"{0}" -NoProfile -ExecutionPolicy Bypass -NoLogo -WindowStyle Hidden -EncodedCommand {1}' -f $psExe, $enc
    Start-Process -FilePath $conhost -ArgumentList $conArgs -WindowStyle Hidden -ErrorAction Stop | Out-Null
  } catch {
    return
  }
  exit 0
}

function Get-ST2StartupInfo {
  # Datos cortos para diagnostico en mensajes de error de arranque (una linea)
  $u = '?'
  $adm = '?'
  try { $u = [Security.Principal.WindowsIdentity]::GetCurrent().Name } catch { }
  try { $adm = Test-IsAdministrator } catch { }
  $wt = if ($env:WT_SESSION) { 'si' } else { 'no' }
  return ('[usuario={0} admin={1} profundidad={2} WT={3} version={4}]' -f $u, $adm, (Get-ST2RelaunchDepth), $wt, $script:ST2Version)
}

function Request-Elevation {
  if (Test-IsAdministrator) { return }

  # Este proceso YA es el relanzado con elevacion y aun asi no es administrador: relanzar de nuevo solo
  # repetiria el UAC sin fin. Frenar y mostrar el motivo.
  if ($env:ST2_ELEV -eq '1') {
    throw ('El proceso relanzado no obtuvo permisos de administrador. Ejecute ST2-PS.bat con clic derecho > Ejecutar como administrador, con un usuario administrador. ' + (Get-ST2StartupInfo))
  }

  $target = $null
  if ($script:ST2Self -and (Test-Path -LiteralPath $script:ST2Self)) { $target = $script:ST2Self }
  if (-not $target) {
    try {
      $p = Get-Variable -Name PSCommandPath -ValueOnly -ErrorAction SilentlyContinue
      if ($p) { $target = $p }
    } catch { }
  }
  if (-not $target) {
    try { if ($MyInvocation.MyCommand.Path) { $target = $MyInvocation.MyCommand.Path } } catch { }
  }
  if (-not $target -and $env:ST2SELF) {
    if (Test-Path -LiteralPath $env:ST2SELF) { $target = $env:ST2SELF }
  }
  if (-not $target) {
    Write-Host 'No se pudo re-lanzar como administrador. Ejecute este archivo como admin.'
    try { Read-Host 'ENTER' | Out-Null } catch { }
    exit 1
  }

  # Copia temporal: si el BAT esta en unidad mapeada/UNC, el proceso elevado no la ve (UAC separa las unidades)
  $runCopy = $null
  try {
    $tmpDir = Join-Path $env:TEMP 'ST2'
    if (-not (Test-Path -LiteralPath $tmpDir)) { $null = New-Item -ItemType Directory -Path $tmpDir -Force }
    $runCopy = Join-Path $tmpDir ('ST2_elev_{0}.tmp' -f $PID)
    Copy-Item -LiteralPath $target -Destination $runCopy -Force -ErrorAction Stop
  } catch {
    $runCopy = $null
  }
  $runPath = if ($runCopy) { $runCopy } else { $target }

  $enc = New-ST2EncodedBoot -Self $target -Run $runPath -DeleteRun ([bool]$runCopy) -EnvSet @('ST2_AUTH_OK', 'ST2_CONHOST', 'ST2_ELEV') -Depth ((Get-ST2RelaunchDepth) + 1)
  $psExe = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
  if (-not (Test-Path -LiteralPath $psExe)) { $psExe = 'powershell.exe' }
  $psArgs = "-NoProfile -ExecutionPolicy Bypass -NoLogo -WindowStyle Hidden -EncodedCommand $enc"

  $psi = New-Object System.Diagnostics.ProcessStartInfo
  if (Test-ST2UseConhost) {
    # Windows Terminal como terminal predeterminada: elevar dentro de conhost clasico
    $psi.FileName = (Join-Path (Get-ST2WinDir) 'System32\conhost.exe')
    $psi.Arguments = ('"{0}" {1}' -f $psExe, $psArgs)
  } else {
    $psi.FileName = $psExe
    $psi.Arguments = $psArgs
  }
  $psi.UseShellExecute = $true
  $psi.Verb = 'runas'
  try {
    [Diagnostics.Process]::Start($psi) | Out-Null
  } catch {
    if ($runCopy) { try { Remove-Item -LiteralPath $runCopy -Force -ErrorAction SilentlyContinue } catch { } }
    Write-Host 'Elevacion cancelada o fallida.'
    try { Read-Host 'ENTER' | Out-Null } catch { }
    exit 1
  }
  exit 0
}

function Initialize-Console {
  # Transicion acceso -> principal: ocultar, agrandar, centrar y recien ahi mostrar
  $hwnd = [IntPtr]::Zero
  try {
    Initialize-ST2ConsoleWinType
    $hwnd = [ST2ConsoleWin]::GetConsoleWindow()
    if ($hwnd -ne [IntPtr]::Zero) {
      [ST2ConsoleWin]::ShowWindow($hwnd, [ST2ConsoleWin]::SW_HIDE) | Out-Null
    }
  } catch { }

  try {
    $host.UI.RawUI.WindowTitle = ("Soluciones Tecnologicas Bejerman - PowerShell v{0}" -f $script:ST2Version)
    $host.UI.RawUI.BackgroundColor = 'Black'
    $host.UI.RawUI.ForegroundColor = 'White'

    $wantW = 118
    $wantH = 32
    $buf = $host.UI.RawUI.BufferSize
    $win = $host.UI.RawUI.WindowSize

    # Primero achicar ventana si hace falta, despues subir buffer, despues ventana final
    if ($win.Width -gt $wantW -or $win.Height -gt $wantH) {
      $win.Width = [Math]::Min($wantW, [Math]::Max(1, $buf.Width))
      $win.Height = [Math]::Min($wantH, [Math]::Max(1, $buf.Height))
      $host.UI.RawUI.WindowSize = $win
      $buf = $host.UI.RawUI.BufferSize
    }

    if ($buf.Width -lt $wantW) {
      $buf.Width = $wantW
      $host.UI.RawUI.BufferSize = $buf
      $buf = $host.UI.RawUI.BufferSize
    }
    if ($buf.Height -lt 200) {
      $buf.Height = 1000
      try { $host.UI.RawUI.BufferSize = $buf } catch { }
      $buf = $host.UI.RawUI.BufferSize
    }

    $win = $host.UI.RawUI.WindowSize
    $win.Width = [Math]::Min($wantW, $buf.Width)
    $win.Height = [Math]::Min($wantH, $buf.Height)
    $host.UI.RawUI.WindowSize = $win
  } catch { }

  Move-ST2ConsoleToCenter

  try {
    if ($hwnd -eq [IntPtr]::Zero) {
      Initialize-ST2ConsoleWinType
      $hwnd = [ST2ConsoleWin]::GetConsoleWindow()
    }
    if ($hwnd -ne [IntPtr]::Zero) {
      [ST2ConsoleWin]::ShowWindow($hwnd, [ST2ConsoleWin]::SW_SHOW) | Out-Null
      [ST2ConsoleWin]::SetForegroundWindow($hwnd) | Out-Null
    }
  } catch { }
}
#endregion

#region Datos compartidos
$script:ST2Version = '2026.12.16a'
$script:AccessConsoleReady = $false
$script:RutaSBOrigen = ''
$script:MenuPad = '  '
$script:RutaSB = $null
$script:TerminalUser = "Terminal: $env:USERNAME"
$script:LogPath = $null
$script:LogDir = $null
$script:ReportPath = $null
$script:ReportPathStable = $null
$script:LastRegAsmDetail = ''
$script:StepOk = 0
$script:StepObs = 0
$script:StepErr = 0
$script:SessionActions = New-Object System.Collections.Generic.List[object]
# Nombres sospechosos / renombrados (se evalua sobre el nombre SIN extension)
# Ej: SB_old.dll, copia_gral.exe, archivo.bak, file__2.dll, tool_ok.exe
$script:RenameTokens = @(
  'old', 'vieja', 'viejo', 'backup', 'bak', 'copia', 'copy',
  'temp', 'tmp', 'renombrado', 'renombrada', 'renombrad', 'funcionaok', 'original', 'antes'
)
# "nuevo/nueva" solo con _ o - (evita "formato nuevo de bancón", etc.)
$script:RenameTokensStrict = @('nuevo', 'nueva')
# Falsos positivos conocidos (no son renombrados)
$script:RenameIgnoreRx = '(?i)banco\s*de\s*c[oó]rdoba|banc[oó]n|formato\s+nuevo\s+de\s+banc'

$script:CompatExes = @(
  'ActAutoWeb.exe'
  'ActivPayRoll.exe'
  'ActivSistema.exe'
  'GRALSQL.EXE'
  'ASCIIBBsql.exe'
  'EnvioPdfsMail.exe'
  'FactElec.exe'
  'SBADmrdo.EXE'
  'SBHLVINC.exe'
  'SBImporEO.exe'
  'SBUPDATE.exe'
  'TCACTIND.exe'
  'ToolbRDO.exe'
  'WSBAuto.exe'
  'ZipSB.exe'
  'Crystal6\SBRptRdoEXE6.exe'
  'CrystalXI\SBRptRdoEXE.exe'
  'CrystalXIMP\SBRptRdoEXEMP.exe'
)

$script:FirewallPrograms = @(
  @{ Name = 'ActAutoWeb.exe'; Rel = 'ActAutoWeb.exe' }
  @{ Name = 'ActivPayRoll.exe'; Rel = 'ActivPayRoll.exe' }
  @{ Name = 'ActivSistema.exe'; Rel = 'ActivSistema.exe' }
  @{ Name = 'GRALSQL.EXE'; Rel = 'GRALSQL.EXE' }
  @{ Name = 'ASCIIBBsql.exe'; Rel = 'ASCIIBBsql.exe' }
  @{ Name = 'EnvioPdfsMail.exe'; Rel = 'EnvioPdfsMail.exe' }
  @{ Name = 'FactElec.exe'; Rel = 'FactElec.exe' }
  @{ Name = 'GenAstosL.exe'; Rel = 'GenAstosL.exe' }
  @{ Name = 'instdrv.exe'; Rel = 'instdrv.exe' }
  @{ Name = 'openssl.exe'; Rel = 'openssl.exe' }
  @{ Name = 'regini.exe'; Rel = 'regini.exe' }
  @{ Name = 'RG3940.exe'; Rel = 'RG3940.exe' }
  @{ Name = 'Sbadmrdo.exe'; Rel = 'Sbadmrdo.exe' }
  @{ Name = 'SBHLVINC.exe'; Rel = 'SBHLVINC.exe' }
  @{ Name = 'SBImporEO.exe'; Rel = 'SBImporEO.exe' }
  @{ Name = 'SBUPDATE.exe'; Rel = 'SBUPDATE.exe' }
  @{ Name = 'TCACTIND.exe'; Rel = 'TCACTIND.exe' }
  @{ Name = 'ToolbRDO.exe'; Rel = 'ToolbRDO.exe' }
  @{ Name = 'WFRIMPCV.EXE'; Rel = 'WFRIMPCV.EXE' }
  @{ Name = 'WSBAuto.exe'; Rel = 'WSBAuto.exe' }
  @{ Name = 'ZipSB.exe'; Rel = 'ZipSB.exe' }
  @{ Name = 'SBRptRdoEXE6.exe'; Rel = 'Crystal6\SBRptRdoEXE6.exe' }
  @{ Name = 'SBRptRdoEXE.exe'; Rel = 'CrystalXI\SBRptRdoEXE.exe' }
  @{ Name = 'SBRptRdoEXEMP.exe'; Rel = 'CrystalXIMP\SBRptRdoEXEMP.exe' }
  @{ Name = 'ConexEFWEBws.exe'; Rel = 'Eflexweb\ConexEFWEBws.exe' }
  @{ Name = 'conexImpEFWws.exe'; Rel = 'Eflexweb\conexImpEFWws.exe' }
  @{ Name = 'ConexINBOX.exe'; Rel = 'Eflexweb\ConexINBOX.exe' }
  @{ Name = 'eFlexMPCobros.exe'; Rel = 'Eflexweb\eFlexMPCobros.exe' }
  @{ Name = 'EnvioMails.exe'; Rel = 'Eflexweb\EnvioMails.exe' }
  @{ Name = 'EW_Autorizaciones.exe'; Rel = 'Eflexweb\EW_Autorizaciones.exe' }
  @{ Name = 'MACTAUT.exe'; Rel = 'Eflexweb\MACTAUT.exe' }
  @{ Name = 'QueryMails.exe'; Rel = 'Eflexweb\QueryMails.exe' }
  @{ Name = 'VerazInformeCredito.exe'; Rel = 'Eflexweb\VerazInformeCredito.exe' }
  @{ Name = 'WebBrowser.exe'; Rel = 'Eflexweb\WebBrowser.exe' }
)

$script:CompatRemoveExes = @(
  'ActAutoWeb.exe'
  'ActivPayRoll.exe'
  'ActivSistema.exe'
  'GRALSQL.EXE'
  'ASCIIBBsql.exe'
  'EnvioPdfsMail.exe'
  'FactElec.exe'
  'GenAstosL.exe'
  'instdrv.exe'
  'openssl.exe'
  'regini.exe'
  'RG3940.exe'
  'Sbadmrdo.exe'
  'SBHLVINC.exe'
  'SBImporEO.exe'
  'SBUPDATE.exe'
  'TCACTIND.exe'
  'ToolbRDO.exe'
  'WFRIMPCV.EXE'
  'WSBAuto.exe'
  'ZipSB.exe'
  'Crystal6\SBRptRdoEXE6.exe'
  'CrystalXI\SBRptRdoEXE.exe'
  'CrystalXIMP\SBRptRdoEXEMP.exe'
  'Eflexweb\ConexEFWEBws.exe'
  'Eflexweb\conexImpEFWws.exe'
  'Eflexweb\ConexINBOX.exe'
  'Eflexweb\eFlexMPCobros.exe'
  'Eflexweb\EnvioMails.exe'
  'Eflexweb\EW_Autorizaciones.exe'
  'Eflexweb\MACTAUT.exe'
  'Eflexweb\QueryMails.exe'
  'Eflexweb\VerazInformeCredito.exe'
  'Eflexweb\WebBrowser.exe'
)

$script:BejermanProcesses = @(
  'Sbadmrdo.EXE'
  'SBRptRdoEXE.EXE'
  'SBRptRdoEXE6.EXE'
  'SBRptRdoEXEMP.EXE'
  'ToolbRDO.EXE'
  'WSBAuto.exe'
  'ActAutoWeb.exe'
  'cgadmsql.exe'
  'contsql.exe'
  'FactElec.exe'
  'sjsql.exe'
  'sjadmsql.exe'
  'ActivSistema.exe'
  'Sbhlvinc.exe'
  'MSACCESS.exe'
  'servicecenterapp.exe'
  'EstuOne.exe'
)

$script:CrystalProcesses = @(
  'SBRptRdoEXE.EXE'
  'SBRptRdoEXE6.EXE'
  'SBRptRdoEXEMP.EXE'
)

$script:SysWowComponents = @(
  'MSVBVM60.DLL'
  'EpsonFPHostControlX.ocx'
  'HasarArgentina.ocx'
  'msflxgrd.ocx'
  'SBHK.dll'
)

$script:TlbPrincipal = @(
  @{ Dll = 'BlueMoon.SambaClientInterface.dll'; Tlb = 'BlueMoon.SambaClientInterface.tlb' }
  @{ Dll = 'BlueMoon.OnvioClientInterface.dll'; Tlb = 'BlueMoon.OnvioClientInterface.tlb' }
  @{ Dll = 'SB.NET.sistemas.database.dll'; Tlb = 'SB.NET.sistemas.database.tlb' }
  @{ Dll = 'SB.NET.sistemas.onvio.dms.onpremise.dll'; Tlb = 'SB.NET.sistemas.onvio.dms.onpremise.tlb' }
  @{ Dll = 'SB.NET.sistemas.afip.dll'; Tlb = 'SB.NET.sistemas.afip.tlb' }
  @{ Dll = 'SB.NET.eflex.informecredito.dll'; Tlb = 'SB.NET.eflex.informecredito.tlb' }
  @{ Dll = 'SB.NET.eflexpublicacionMP.dll'; Tlb = 'SB.NET.eflexpublicacionMP.tlb' }
  @{ Dll = 'SB.NET.WEB.Queries.dll'; Tlb = 'SB.NET.WEB.Queries.tlb' }
)

$script:TlbComplementarias = @(
  @{ Dll = 'bluemoon.coreservices.web.models.dll'; Tlb = 'bluemoon.coreservices.web.models.tlb' }
)

$script:RegionalSettings = @{
  sCurrency        = '$'
  sDate            = '/'
  sGrouping        = '3;0'
  sMonGrouping     = '0123456789'
  sNativeDigits    = '0123456789'
  sNegativeSign    = '-'
  sPositiveSign    = ''
  sTime            = ':'
  iCalendarType    = '1'
  iCurrDigits      = '2'
  iDigits          = '2'
  NumShape         = '1'
  iFirstDayOfWeek  = '6'
  iFirstWeekOfYear = '0'
  iLZero           = '1'
  iNegNumber       = '1'
  iTimePrefix      = '0'
  Locale           = '00002C0A'
  LocaleName       = 'es-AR'
  s1159            = 'a.m.'
  s2359            = 'p.m.'
  sCountry         = 'Argentina'
  sDecimal         = ','
  sLanguage        = 'ESS'
  sList            = ';'
  sLongDate        = "dddd, dd 'de' MMMM 'de' yyyy"
  sMonDecimalSep   = ','
  sMonThousandSep  = '.'
  sShortDate       = 'dd/MM/yyyy'
  sThousand        = '.'
  sTimeFormat      = 'HH:mm:ss tt'
  sShortTime       = 'HH:mm tt'
  sYearMonth       = "MMMM 'de' yyyy"
  iCountry         = '54'
  iCurrency        = '2'
  iDate            = '1'
  iMeasure         = '0'
  iNegCurr         = '9'
  iPaperSize       = '9'
  iTime            = '1'
  iTLZero          = '1'
}
#endregion

#region Log y feedback
function Initialize-ST2Log {
  $script:LogDir = Join-Path $env:TEMP 'ST2'
  if (-not (Test-Path -LiteralPath $script:LogDir)) {
    $null = New-Item -ItemType Directory -Path $script:LogDir -Force
  }
  $stamp = Get-Date -Format 'yyyyMMdd_HHmmss'
  $script:LogPath = Join-Path $script:LogDir ("ST2_{0}.log" -f $stamp)
  $script:ReportPath = Join-Path $script:LogDir ("ST2_informe_{0}.txt" -f $stamp)
  $script:ReportPathStable = Join-Path $script:LogDir 'ST2_informe_sesion.txt'
  $global:ST2ReportPath = $script:ReportPath
  $script:SessionActions = New-Object System.Collections.Generic.List[object]
  Write-ST2Log ("=== ST2 v{0} session start user={1} computer={2} admin={3} ===" -f $script:ST2Version, $env:USERNAME, $env:COMPUTERNAME, (Test-IsAdministrator))
  $null = Update-SessionReportFile
}

function Write-ST2Environment {
  # Una linea en el LOG de sesion (no va al informe ni crea archivos): datos del entorno para diagnosticar campo.
  $os = ''
  try { $os = [string](Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction Stop).Caption } catch {
    try { $os = [string](Get-WmiObject -Class Win32_OperatingSystem -ErrorAction Stop).Caption } catch { }
  }
  $build = Get-ST2OsBuild
  $clr = ''
  try { $clr = [string]$PSVersionTable.CLRVersion } catch { }
  $procBits = if ([IntPtr]::Size -eq 8) { '64' } else { '32' }
  $osBits = if ($env:PROCESSOR_ARCHITEW6432 -or ($env:PROCESSOR_ARCHITECTURE -match '64')) { '64' } else { '32' }
  $hostKind = if ($env:WT_SESSION) { 'WindowsTerminal' } else { 'conhost' }
  $lang = ''
  try { $lang = [string]$ExecutionContext.SessionState.LanguageMode } catch { }
  Write-ST2Log ("ENV os='{0}' build={1} ps={2} clr={3} proceso={4}bit so={5}bit host={6} conhost_relanzado={7} langmode={8}" -f `
      $os, $build, $PSVersionTable.PSVersion, $clr, $procBits, $osBits, $hostKind, ($env:ST2_CONHOST -eq '1'), $lang)
}

function Write-ST2Log {
  param(
    [Parameter(Mandatory)][string]$Message,
    [ValidateSet('INFO', 'OK', 'OBS', 'ERROR', 'WARN')]
    [string]$Level = 'INFO'
  )
  if (-not $script:LogPath) { return }
  $line = '{0:yyyy-MM-dd HH:mm:ss} [{1}] {2}' -f (Get-Date), $Level, $Message
  try {
    Add-Content -LiteralPath $script:LogPath -Value $line -Encoding UTF8 -ErrorAction Stop
  } catch {
    # No abortar por fallo de log
  }
}

function Get-FriendlyResultText {
  param([string]$Result = '')
  if (-not $Result) { return 'Sin resultado registrado.' }
  $ok = 0; $obs = 0; $err = 0
  if ($Result -match 'OK=(\d+)') { $ok = [int]$Matches[1] }
  if ($Result -match 'OBS=(\d+)') { $obs = [int]$Matches[1] }
  if ($Result -match 'ERROR=(\d+)') { $err = [int]$Matches[1] }
  if ($err -gt 0) {
    return ('Finalizo con errores ({0} OK, {1} observaciones, {2} errores).' -f $ok, $obs, $err)
  }
  if ($obs -gt 0) {
    return ('Finalizo con observaciones ({0} OK, {1} observaciones).' -f $ok, $obs)
  }
  if ($ok -gt 0) {
    return ('Finalizo correctamente ({0} pasos OK).' -f $ok)
  }
  return $Result
}

function Get-FriendlyCountsText {
  param($Counts = $null)
  if ($null -eq $Counts) { return @() }
  $map = @{
    ok              = 'Correctos'
    fail            = 'Con fallo'
    error           = 'Con fallo'
    missing         = 'No encontrados'
    omitidas        = 'Omitidos'
    omitidas_no_COM = 'Omitidos (no registrables)'
    omitidas_nombre = 'Omitidos (nombre sospechoso)'
    exe_ok          = 'Ejecutables OK'
    exe_fail        = 'Ejecutables con fallo'
    nocom           = 'No registrables'
    skip            = 'Omitidos'
    eliminadas      = 'Impresoras eliminadas'
    compat_eliminadas = 'Entradas RUNASADMIN eliminadas'
    revisadas       = 'Entradas revisadas'
    finalizados     = 'Procesos finalizados'
    analizados      = 'Analizados'
    coincidencias   = 'Coincidencias'
    scanned         = 'Archivos analizados'
    faltantes       = 'Faltan en local'
    updates_nuevo   = 'Updates mas nuevo (local viejo)'
    local_nuevo     = 'Local mas nuevo (informativo)'
    relevantes      = 'Diferencias relevantes'
    destinos        = 'Destinos LOCAL unicos'
    archivos        = 'Archivos'
    carpetas        = 'Carpetas'
    con_version     = 'Con version'
    no_carga        = 'No cargan (dependencias?)'
  }
  $lines = New-Object System.Collections.Generic.List[string]
  try {
    if ($Counts -is [hashtable] -or $Counts -is [System.Collections.IDictionary]) {
      if ($Counts.Count -eq 0) { return @() }
      foreach ($k in ($Counts.Keys | Sort-Object)) {
        $ks = [string]$k
        $label = if ($map.ContainsKey($ks)) { $map[$ks] } else { $ks }
        $lines.Add(('  - {0}: {1}' -f $label, $Counts[$k]))
      }
    }
  } catch { }
  return @($lines)
}

function Build-SessionReportText {
  $sb = New-Object System.Text.StringBuilder
  [void]$sb.AppendLine('============================================================')
  [void]$sb.AppendLine(('  INFORME DE SESION ST2  v{0}' -f $script:ST2Version))
  [void]$sb.AppendLine('============================================================')
  [void]$sb.AppendLine(('Fecha:   {0:dd/MM/yyyy HH:mm:ss}' -f (Get-Date)))
  [void]$sb.AppendLine(('Usuario: {0}' -f $env:USERNAME))
  [void]$sb.AppendLine(('Equipo:  {0}' -f $env:COMPUTERNAME))
  [void]$sb.AppendLine(('RutaSB:  {0}' -f $script:RutaSB))
  [void]$sb.AppendLine('')
  [void]$sb.AppendLine('Este informe se actualiza al terminar cada operacion.')
  [void]$sb.AppendLine('============================================================')
  [void]$sb.AppendLine('')

  $actionCount = 0
  try {
    if ($null -ne $script:SessionActions) { $actionCount = [int]$script:SessionActions.Count }
  } catch { $actionCount = 0 }

  if ($actionCount -eq 0) {
    [void]$sb.AppendLine('Todavia no se ejecuto ninguna operacion en esta sesion.')
    [void]$sb.AppendLine('')
    return $sb.ToString()
  }

  $n = 0
  foreach ($a in $script:SessionActions) {
    $n++
    [void]$sb.AppendLine('------------------------------------------------------------')
    [void]$sb.AppendLine(('{0}. {1}' -f $n, [string]$a.Title))
    [void]$sb.AppendLine(('   Hora:      {0:HH:mm:ss}' -f $a.Time))
    if ($a.Description) {
      [void]$sb.AppendLine(('   Que hizo:  {0}' -f [string]$a.Description))
    }
    [void]$sb.AppendLine(('   Resultado: {0}' -f (Get-FriendlyResultText -Result ([string]$a.Result))))
    $countLines = @(Get-FriendlyCountsText -Counts $a.Counts)
    if ($countLines.Count -gt 0) {
      [void]$sb.AppendLine('   Detalle:')
      foreach ($cl in $countLines) { [void]$sb.AppendLine(('   {0}' -f ([string]$cl).TrimStart())) }
    }
    $skips = @()
    try { if ($null -ne $a.SkipList) { foreach ($s in $a.SkipList) { $skips += [string]$s } } } catch { }
    if ($skips.Count -gt 0) {
      [void]$sb.AppendLine(('   Omitidos ({0}):' -f $skips.Count))
      $max = [Math]::Min(40, $skips.Count)
      for ($i = 0; $i -lt $max; $i++) {
        [void]$sb.AppendLine(('     - {0}' -f $skips[$i]))
      }
      if ($skips.Count -gt 40) {
        [void]$sb.AppendLine(('     ... y {0} mas' -f ($skips.Count - 40)))
      }
    }
    $fails = @()
    try { if ($null -ne $a.FailList) { foreach ($f in $a.FailList) { $fails += [string]$f } } } catch { }
    if ($fails.Count -gt 0) {
      [void]$sb.AppendLine(('   Problemas ({0}):' -f $fails.Count))
      $maxF = [Math]::Min(40, $fails.Count)
      for ($i = 0; $i -lt $maxF; $i++) {
        [void]$sb.AppendLine(('     - {0}' -f $fails[$i]))
      }
      if ($fails.Count -gt 40) {
        [void]$sb.AppendLine(('     ... y {0} mas' -f ($fails.Count - 40)))
      }
    }
    [void]$sb.AppendLine('')
  }
  [void]$sb.AppendLine('============================================================')
  [void]$sb.AppendLine('Fin del informe.')
  return $sb.ToString()
}

function Update-SessionReportFile {
  $path = $script:ReportPath
  if (-not $path) { $path = $global:ST2ReportPath }
  if (-not $path) { return $false }

  # Copia estable (siempre el mismo nombre) + la version con timestamp
  $stable = $null
  if ($script:LogDir) {
    $stable = Join-Path $script:LogDir 'ST2_informe_sesion.txt'
  }

  try {
    $text = [string](Build-SessionReportText)
    if ([string]::IsNullOrEmpty($text)) {
      $text = 'Informe vacio (sin contenido generado).'
    }
    $dir = Split-Path -Parent $path
    if ($dir -and -not (Test-Path -LiteralPath $dir)) {
      $null = New-Item -ItemType Directory -Path $dir -Force
    }
    $utf8 = New-Object System.Text.UTF8Encoding $true
    [System.IO.File]::WriteAllText($path, $text, $utf8)
    if ($stable) {
      [System.IO.File]::WriteAllText($stable, $text, $utf8)
      $script:ReportPathStable = $stable
    }
    try {
      $len = (Get-Item -LiteralPath $path -ErrorAction Stop).Length
      Write-ST2Log ("Informe TXT actualizado ({0} bytes): {1}" -f $len, $path) 'INFO'
    } catch { }
    return $true
  } catch {
    $msg = $_.Exception.Message
    try { Write-ST2Log ("Informe TXT ERROR al guardar: {0}" -f $msg) 'ERROR' } catch { }
    try {
      Write-Host ("    [OBS] No se pudo guardar el informe TXT: {0}" -f $msg) -ForegroundColor Yellow
    } catch { }
    return $false
  }
}

function Add-SessionAction {
  param(
    [Parameter(Mandatory)][string]$Title,
    [string]$Description = '',
    [string]$Result = '',
    $Counts = @{},
    [string[]]$FailList = @(),
    [string[]]$SkipList = @()
  )
  if ($null -eq $Counts) { $Counts = @{} }
  if (-not $script:SessionActions) {
    $script:SessionActions = New-Object System.Collections.Generic.List[object]
  }
  $script:SessionActions.Add([pscustomobject]@{
      Time        = Get-Date
      Title       = $Title
      Description = $Description
      Result      = $Result
      Counts      = $Counts
      FailList    = @($FailList)
      SkipList    = @($SkipList)
    })
  $null = Update-SessionReportFile
}

function Test-IsSuspiciousName {
  param([Parameter(Mandatory)][string]$Name)
  if ([string]::IsNullOrWhiteSpace($Name)) { return $false }
  $n = $Name
  if ($n -match $script:RenameIgnoreRx) { return $false }

  if ($n -match '__|_$' ) { return $true }

  $stem = [System.IO.Path]::GetFileNameWithoutExtension($n)
  if ([string]::IsNullOrWhiteSpace($stem)) { $stem = $n }

  foreach ($tok in $script:RenameTokens) {
    if ($n -match ('(?i)(^|[_\-\s\.\[\(]){0}([_\-\s\.\]\)]|$)' -f [regex]::Escape($tok))) {
      return $true
    }
  }
  foreach ($tok in $script:RenameTokensStrict) {
    if ($n -match ('(?i)(^|[_\-\.]){0}([_\-\.]|$)' -f [regex]::Escape($tok))) {
      return $true
    }
  }

  if ($stem -match '(?i)(^|[_\-])ok([_\-]|$)') { return $true }
  if ($stem -match '(?i)\(\d+\)$') { return $true }
  if ($stem -match '(?i)\s-\s*copy$') { return $true }

  return $false
}

function Get-SuspiciousReason {
  param([Parameter(Mandatory)][string]$Name)
  $n = $Name
  if ($n -match $script:RenameIgnoreRx) { return '' }
  if ($n -match '__') { return 'doble guion bajo (__)' }
  if ($n -match '_$') { return 'termina en _' }
  $stem = [System.IO.Path]::GetFileNameWithoutExtension($n)
  if ([string]::IsNullOrWhiteSpace($stem)) { $stem = $n }
  foreach ($tok in $script:RenameTokens) {
    if ($n -match ('(?i)(^|[_\-\s\.\[\(]){0}([_\-\s\.\]\)]|$)' -f [regex]::Escape($tok))) {
      return ('contiene "{0}"' -f $tok)
    }
  }
  foreach ($tok in $script:RenameTokensStrict) {
    if ($n -match ('(?i)(^|[_\-\.]){0}([_\-\.]|$)' -f [regex]::Escape($tok))) {
      return ('contiene "{0}"' -f $tok)
    }
  }
  if ($stem -match '(?i)(^|[_\-])ok([_\-]|$)') { return 'contiene "ok"' }
  if ($stem -match '(?i)\(\d+\)$') { return 'sufijo (n)' }
  if ($stem -match '(?i)\s-\s*copy$') { return 'sufijo - Copy' }
  return 'patron sospechoso'
}

function Get-RegSvrClass {
  param([int]$Code)
  # regsvr32: 0 OK | 1 args | 2 OleInitialize | 3 LoadLibrary fallo | 4 sin DllRegisterServer | 5 DllRegisterServer fallo
  # 4 = no es COM (esperado, no es error). 3 = no carga (dependencia faltante / bitness): observacion.
  switch ($Code) {
    0 { return 'OK' }
    4 { return 'NOCOM' }
    3 { return 'LOADFAIL' }
    default { return 'ERROR' }
  }
}

function ConvertTo-RegExePath {
  # Ruta de proveedor PowerShell -> ruta para reg.exe (HKLM\..., HKCU\..., HKU\...)
  param([Parameter(Mandatory)][string]$PsPath)
  $p = $PsPath
  $p = $p -replace '^(?i)Registry::HKEY_USERS\\', 'HKU\'
  $p = $p -replace '^(?i)Registry::HKEY_LOCAL_MACHINE\\', 'HKLM\'
  $p = $p -replace '^(?i)HKCU:\\?', 'HKCU\'
  $p = $p -replace '^(?i)HKLM:\\?', 'HKLM\'
  return $p.TrimEnd('\')
}

function Backup-ST2RegKeys {
  # Exporta claves a .reg en la carpeta ST2 (TEMP) antes de modificarlas. Devuelve los archivos creados.
  param(
    [Parameter(Mandatory)][string]$Tag,
    [string[]]$Keys = @()
  )
  $saved = New-Object System.Collections.Generic.List[string]
  if (-not $script:LogDir) { return @() }
  $stamp = Get-Date -Format 'yyyyMMdd_HHmmss'
  $i = 0
  foreach ($k in $Keys) {
    $i++
    $file = Join-Path $script:LogDir ('ST2_respaldo_{0}_{1}_{2}.reg' -f $Tag, $stamp, $i)
    $prev = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
      & reg.exe export $k $file /y 2>&1 | Out-Null
      if ($LASTEXITCODE -eq 0 -and (Test-Path -LiteralPath $file)) {
        $saved.Add($file)
        Write-ST2Log ("Respaldo reg OK: {0} -> {1}" -f $k, $file) 'INFO'
      } else {
        Write-ST2Log ("Respaldo reg omitido (clave ausente?): {0}" -f $k) 'INFO'
      }
    } catch {
      Write-ST2Log ("Respaldo reg fallo: {0} :: {1}" -f $k, $_.Exception.Message) 'OBS'
    } finally {
      $ErrorActionPreference = $prev
    }
  }
  return @($saved)
}

function Write-SimpleProgress {
  param(
    [int]$Current,
    [int]$Total,
    [string]$Label = ''
  )
  if ($Total -le 0) { return }
  $name = if ($Label.Length -gt 40) { $Label.Substring(0, 37) + '...' } else { $Label }
  $line = '    [{0}/{1}] {2}' -f $Current, $Total, $name
  # Rellenar hasta el ancho de consola para borrar restos del archivo anterior (mismo renglón con `r)
  $width = 79
  try {
    if ($Host.UI.RawUI.WindowSize.Width -gt 10) {
      $width = $Host.UI.RawUI.WindowSize.Width - 1
    }
  } catch { }
  if ($line.Length -gt $width) { $line = $line.Substring(0, $width) }
  Write-Host ("`r{0}" -f $line.PadRight($width)) -NoNewline
  if ($Current -ge $Total) { Write-Host '' }
}

function Reset-StepCounters {
  $script:StepOk = 0
  $script:StepObs = 0
  $script:StepErr = 0
}

function Complete-Step {
  param(
    [ValidateSet('OK', 'OBS', 'ERROR')]
    [string]$Status = 'OK',
    [string]$Message = '',
    [string]$Detail = ''
  )
  switch ($Status) {
    'OK' {
      $script:StepOk++
      $msg = if ($Message) { $Message } else { 'Paso completado.' }
      Write-Status -Status OK -Message $msg
      Write-ST2Log ("{0} {1}" -f $msg, $Detail).Trim() 'OK'
    }
    'OBS' {
      $script:StepObs++
      $msg = if ($Message) { $Message } else { 'Paso completado con observaciones.' }
      Write-Status -Status OBS -Message $msg
      if ($Detail) { Write-Host ("          {0}" -f $Detail) -ForegroundColor DarkYellow }
      Write-ST2Log ("{0} | {1}" -f $msg, $Detail).Trim() 'OBS'
    }
    'ERROR' {
      $script:StepErr++
      $msg = if ($Message) { $Message } else { 'Paso con errores.' }
      Write-Status -Status ERROR -Message $msg
      if ($Detail) { Write-Host ("            {0}" -f $Detail) -ForegroundColor DarkRed }
      Write-ST2Log ("{0} | {1}" -f $msg, $Detail).Trim() 'ERROR'
    }
  }
  Write-Host ''
}

function Show-RoutineSummary {
  param(
    [string]$Title = 'Resumen',
    [string]$Description = '',
    [hashtable]$Counts = @{},
    [string[]]$FailList = @(),
    [string[]]$SkipList = @()
  )
  # Sin contadores en pantalla; se guardan para el menu de resumen/log
  Write-ST2Log ('SUMMARY {0} OK={1} OBS={2} ERR={3}' -f $Title, $script:StepOk, $script:StepObs, $script:StepErr)
  $result = 'OK={0} OBS={1} ERROR={2}' -f $script:StepOk, $script:StepObs, $script:StepErr
  Add-SessionAction -Title $Title -Description $Description -Result $result -Counts $Counts -FailList $FailList -SkipList $SkipList
  Write-Host ''
  Write-Host '  >> Informe de la sesion actualizado.' -ForegroundColor Cyan
  Write-Host '     Ver detalle: menu principal > 4 (informe de sesion).' -ForegroundColor DarkGray
  $showPath = $script:ReportPathStable
  if (-not $showPath) { $showPath = $script:ReportPath }
  if ($showPath) {
    Write-Host ('     Archivo: {0}' -f $showPath) -ForegroundColor DarkGray
  }
}

function Confirm-Action {
  param(
    [Parameter(Mandatory)][string]$Title,
    [string[]]$Warnings = @()
  )
  Write-Host ''
  Write-Host $Title -ForegroundColor Yellow
  foreach ($w in $Warnings) {
    Write-Host ("  - {0}" -f $w) -ForegroundColor Yellow
  }
  Write-Host ''
  $opt = Read-Host 'Continuar? s/n'
  $ok = ($opt -and $opt.Trim().ToLowerInvariant() -eq 's')
  Write-ST2Log ("CONFIRM '{0}' => {1}" -f $Title, $(if ($ok) { 'SI' } else { 'NO' })) 'WARN'
  return $ok
}

function Ask-YesNo {
  param([string]$Question)
  Write-Host ''
  Write-Host $Question -ForegroundColor Yellow
  $opt = Read-Host 'Opcion s/n'
  return ($opt -and $opt.Trim().ToLowerInvariant() -eq 's')
}

function Invoke-RegisterFiles {
  param(
    [Parameter(Mandatory)][System.IO.FileInfo[]]$Files,
    [string]$Context = 'registro'
  )
  $ok = 0
  $nocom = 0
  $err = 0
  $skip = 0
  $load = 0
  $failList = New-Object System.Collections.Generic.List[string]
  $skipList = New-Object System.Collections.Generic.List[string]
  $loadList = New-Object System.Collections.Generic.List[string]
  $total = $Files.Count
  $i = 0
  foreach ($f in $Files) {
    $i++
    Write-SimpleProgress -Current $i -Total $total -Label $f.Name
    if (Test-IsSuspiciousName -Name $f.Name) {
      $skip++
      $skipList.Add($f.Name)
      Write-ST2Log ("{0} skip renombrada/sospechosa: {1}" -f $Context, $f.Name) 'OBS'
      continue
    }
    $code = Invoke-RegSvr32 -TargetPath $f.FullName
    $cls = Get-RegSvrClass -Code $code
    switch ($cls) {
      'OK' { $ok++ }
      'NOCOM' {
        $nocom++
        Write-ST2Log ("{0} no-COM (esperado, no se registra): {1} code={2}" -f $Context, $f.Name, $code) 'INFO'
      }
      'LOADFAIL' {
        $load++
        $loadList.Add(('{0} (no carga, code={1})' -f $f.Name, $code))
        Write-ST2Log ("{0} no carga (dependencia faltante o bitness): {1} code={2}" -f $Context, $f.Name, $code) 'OBS'
      }
      default {
        $err++
        $failList.Add(('{0} (code={1})' -f $f.Name, $code))
        Write-ST2Log ("{0} error: {1} code={2}" -f $Context, $f.Name, $code) 'ERROR'
      }
    }
  }
  return [pscustomobject]@{
    Ok       = $ok
    NoCom    = $nocom
    Err      = $err
    Skip     = $skip
    Load     = $load
    FailList = @($failList)
    SkipList = @($skipList)
    LoadList = @($loadList)
    Total    = $total
  }
}
#endregion

#region UI helpers
function Get-ConsoleWidth {
  try {
    $w = [int]$Host.UI.RawUI.WindowSize.Width
    if ($w -ge 40) { return $w }
  } catch { }
  return 80
}

function Get-CenteredLine {
  param(
    [Parameter(Mandatory)][string]$Text,
    [int]$Width = 0
  )
  if ($Width -le 0) { $Width = Get-ConsoleWidth }
  if ($Text.Length -ge $Width) {
    return $Text.Substring(0, [Math]::Max(1, $Width - 1))
  }
  $pad = [int][Math]::Floor(($Width - $Text.Length) / 2)
  return ((' ' * $pad) + $Text)
}

function Write-HostFit {
  param(
    [string]$Text = '',
    [ConsoleColor]$ForegroundColor = 'Gray'
  )
  $w = Get-ConsoleWidth
  if ($null -eq $Text) { $Text = '' }
  if ($Text.Length -ge $w) {
    $Text = $Text.Substring(0, [Math]::Max(1, $w - 1))
  }
  Write-Host $Text -ForegroundColor $ForegroundColor
}

function Write-RoutineHeader {
  param(
    [Parameter(Mandatory)][string]$Title
  )
  Write-Host '===============================================' -ForegroundColor DarkCyan
  Write-Host ('  >>  {0}' -f $Title) -ForegroundColor Cyan
  Write-Host '===============================================' -ForegroundColor DarkCyan
  Write-Host ''
}

function Write-RoutineFooter {
  param([Parameter(Mandatory)][string]$Title)
  Write-Host '===============================================' -ForegroundColor DarkCyan
  Write-Host ('   {0}' -f $Title) -ForegroundColor White
  Write-Host '===============================================' -ForegroundColor DarkCyan
}

function Write-NoticeBox {
  # Aviso destacado (reinicio, cerrar sesion, etc.): mismo ancho que los encabezados de rutina
  param([Parameter(Mandatory)][string[]]$Lines)
  $rule = ('-' * 47)
  Write-Host ''
  Write-Host $rule -ForegroundColor Yellow
  Write-Host '  IMPORTANTE' -ForegroundColor Yellow
  foreach ($l in $Lines) { Write-Host ('  {0}' -f $l) -ForegroundColor Gray }
  Write-Host $rule -ForegroundColor Yellow
  Write-Host ''
}

function Fit-ConsoleToContent {
  # Recorta la ventana justo debajo del ultimo texto (sin hueco vacio enorme).
  param([int]$ExtraLines = 2, [int]$MinHeight = 16, [int]$MaxHeight = 42)
  try {
    $ui = $Host.UI.RawUI
    $y = [int]$ui.CursorPosition.Y
    $need = [Math]::Max($MinHeight, $y + $ExtraLines)
    $need = [Math]::Min($need, $MaxHeight)

    $buf = $ui.BufferSize
    if ($buf.Height -lt $need) {
      $buf.Height = [Math]::Max($need, 200)
      $ui.BufferSize = $buf
      $buf = $ui.BufferSize
    }

    $win = $ui.WindowSize
    $newH = [Math]::Min($need, $buf.Height)
    if ($win.Height -ne $newH) {
      $win.Height = $newH
      $ui.WindowSize = $win
    }
  } catch { }
  Move-ST2ConsoleToCenter
}

function Expand-ConsoleForWork {
  # Pantallas de trabajo (listados largos): ventana mas alta + scroll.
  param([int]$Height = 40)
  try {
    $ui = $Host.UI.RawUI
    $buf = $ui.BufferSize
    if ($buf.Height -lt 500) {
      $buf.Height = 1000
      try { $ui.BufferSize = $buf } catch { }
      $buf = $ui.BufferSize
    }
    $win = $ui.WindowSize
    $win.Height = [Math]::Min($Height, $buf.Height)
    $w = Get-ConsoleWidth
    if ($w -lt 80) { $win.Width = [Math]::Min(90, $buf.Width) }
    $ui.WindowSize = $win
  } catch { }
  Move-ST2ConsoleToCenter
}

function Write-BannerAscii {
  # Logo original completo (BEJERMAN + THOMSON REUTERS), centrado
  $w = Get-ConsoleWidth
  $rule = ('=' * [Math]::Max(20, $w - 1))
  $ver = ('ST2 PowerShell  v{0}' -f $script:ST2Version)

  Write-Host $rule -ForegroundColor DarkCyan
  Write-Host (Get-CenteredLine -Text $ver -Width $w) -ForegroundColor Gray
  Write-Host ''

  $art = @(
    '                ####          ##                                ####'
    '               ##    ##  ### ####  ###  #### ##   ###    ###    ## ##  ###   ##  ###  #### #### ##   ###   ####'
    '               ###   ## ##    ##  ## ## ## ## ##    ##  ##      ## ## ## ##  ## ## ## #### ## ## ##    ##  ## ##'
    '                ###  ## ###   ##  ## ## ## ## ##  ####  ###     ####  ## ##  ## ## ## ##   ## ## ##  ####  ## ##'
    '                 ### ##  ###  ##  ##### ## ## ## ## ##   ###    ## ## #####  ## ##### ##   ## ## ## ## ##  ## ##'
    '                  ## ##   ##  ##  ##    ## ## ## ## ##    ##    ## ## ##     ## ##    ##   ## ## ## ## ##  ## ##'
    '               ####  ## ###    ##  #### ## ## ##  ## ## ###     ####   ####  ##  #### ##   ## ## ##  ## ## ## ##'
    '                                                                           ###'
    ''
    '          ###### ##  ##  ######  ##    ## #####  ######  ##    ##    #####  #####  ##  ## ###### ##### #####  #####'
    '            ##   ##  ##  ##  ##  ###  ### ##     ##  ##  ###   ##    ##  #  ##     ##  ##   ##   ##    ##  #  ##'
    '            ##   ######  ##  ##  ## ## ## #####  ##  ##  ## #  ##    #####  ####   ##  ##   ##   ####  ####   #####'
    '            ##   ##  ##  ##  ##  ##    ##    ##  ##  ##  ##  # ##    ## ##  ##     ##  ##   ##   ##    ## ##     ##'
    '            ##   ##  ##  ######  ##    ## #####  ######  ##   ###    ##  ## #####  ######   ##   ##### ##  ## #####'
  )
  $artMax = 0
  foreach ($a in $art) { if ($a.Length -gt $artMax) { $artMax = $a.Length } }

  # Asegurar ancho suficiente para que no se corte el logo
  try {
    $ui = $Host.UI.RawUI
    $need = [Math]::Max($artMax + 2, 118)
    $buf = $ui.BufferSize
    if ($buf.Width -lt $need) {
      $buf.Width = $need
      $ui.BufferSize = $buf
      $buf = $ui.BufferSize
    }
    $win = $ui.WindowSize
    if ($win.Width -lt [Math]::Min($need, $buf.Width)) {
      $win.Width = [Math]::Min($need, $buf.Width)
      $ui.WindowSize = $win
    }
    $w = Get-ConsoleWidth
  } catch { }

  $left = [Math]::Max(0, [int][Math]::Floor(($w - $artMax) / 2))
  $pad = (' ' * $left)
  Write-Host ''
  foreach ($a in $art) {
    if ([string]::IsNullOrEmpty($a)) { Write-Host ''; continue }
    Write-Host ($pad + $a) -ForegroundColor DarkYellow
  }
  Write-Host ''
  Write-Host $rule -ForegroundColor DarkCyan
}

function Write-MenuBox {
  param(
    [string]$Title,
    [string[]]$Items
  )
  try {
    $Host.UI.RawUI.CursorPosition = @{ X = 0; Y = 0 }
  } catch { }
  Clear-Host

  $width = [Math]::Max(60, (Get-ConsoleWidth) - 1)
  $full = ('=' * $width)

  # Armar bloque de contenido y centrarlo ENTERO (mismo margen = no queda torcido)
  $rows = New-Object System.Collections.Generic.List[object]
  [void]$rows.Add([pscustomobject]@{ Kind = 'title'; Text = ('>>  {0}' -f $Title) })
  [void]$rows.Add([pscustomobject]@{ Kind = 'blank'; Text = '' })
  [void]$rows.Add([pscustomobject]@{ Kind = 'brand'; Text = 'Soluciones Tecnologicas' })
  [void]$rows.Add([pscustomobject]@{ Kind = 'meta'; Text = ('{0}  |  v{1}' -f $script:TerminalUser, $script:ST2Version) })
  [void]$rows.Add([pscustomobject]@{ Kind = 'blank'; Text = '' })
  [void]$rows.Add([pscustomobject]@{ Kind = 'soft'; Text = '' })
  [void]$rows.Add([pscustomobject]@{ Kind = 'blank'; Text = '' })

  foreach ($item in $Items) {
    $t = $item.Trim()
    if ($t -match '^(\d+(?:\.\d+)?)\s*-\s*(.+)$') {
      [void]$rows.Add([pscustomobject]@{ Kind = 'opt'; Num = $Matches[1]; Label = $Matches[2]; Text = ('[ {0} ]  {1}' -f $Matches[1], $Matches[2]) })
    } else {
      [void]$rows.Add([pscustomobject]@{ Kind = 'text'; Text = $t })
    }
    [void]$rows.Add([pscustomobject]@{ Kind = 'blank'; Text = '' })
  }

  [void]$rows.Add([pscustomobject]@{ Kind = 'soft'; Text = '' })

  $blockW = 24
  foreach ($r in $rows) {
    if ($r.Kind -eq 'blank' -or $r.Kind -eq 'soft') { continue }
    if ($r.Text.Length -gt $blockW) { $blockW = $r.Text.Length }
  }
  $blockW = [Math]::Min($blockW, $width - 4)
  $left = [Math]::Max(2, [int][Math]::Floor(($width - $blockW) / 2))
  $pad = (' ' * $left)
  $script:MenuPad = $pad
  $soft = ($pad + ('-' * $blockW))

  Write-Host $full -ForegroundColor DarkCyan
  Write-Host ''
  foreach ($r in $rows) {
    switch ($r.Kind) {
      'blank' { Write-Host ''; break }
      'soft'  { Write-Host $soft -ForegroundColor DarkCyan; break }
      'title' {
        Write-Host ($pad + $r.Text) -ForegroundColor Cyan
        break
      }
      'brand' {
        # Amarillo solo en la marca (no en todos los numeros)
        Write-Host ($pad + $r.Text) -ForegroundColor Yellow
        break
      }
      'meta' {
        Write-Host ($pad + $r.Text) -ForegroundColor DarkGray
        break
      }
      'hint' {
        Write-Host ($pad + $r.Text) -ForegroundColor DarkGray
        break
      }
      'opt' {
        Write-Host $pad -NoNewline
        Write-Host ('[ {0} ]  ' -f $r.Num) -ForegroundColor Cyan -NoNewline
        Write-Host $r.Label -ForegroundColor White
        break
      }
      default {
        Write-Host ($pad + $r.Text) -ForegroundColor White
      }
    }
  }
  Write-Host ''
  Write-Host $full -ForegroundColor DarkCyan
}

function Read-MenuOption {
  param([string]$Prompt = 'Opcion')
  $pad = if ($script:MenuPad) { $script:MenuPad } else { '  ' }
  Write-Host $pad -NoNewline
  $raw = Read-Host $Prompt
  if ($null -eq $raw) { return '' }
  return (($raw -replace '\s', '') -replace ',', '.')
}

function Ask-ExitOrContinue {
  Write-Host ''
  $opt = Read-Host 'Salir? s/n'
  if ($opt -and $opt.Trim().ToLowerInvariant() -eq 's') {
    Write-ST2Log 'Session end (user exit)'
    exit 0
  }
}

function Write-Status {
  param(
    [ValidateSet('OK', 'OBS', 'ERROR', 'INFO')]
    [string]$Status,
    [string]$Message
  )
  switch ($Status) {
    'OK' {
      Write-Host '  [OK] ' -ForegroundColor Green -NoNewline
      Write-Host $Message -ForegroundColor Green
    }
    'OBS' {
      Write-Host '  [OBS] ' -ForegroundColor Yellow -NoNewline
      Write-Host $Message -ForegroundColor Yellow
    }
    'ERROR' {
      Write-Host '  [ERROR] ' -ForegroundColor Red -NoNewline
      Write-Host $Message -ForegroundColor Red
    }
    default {
      Write-Host '  [INFO] ' -ForegroundColor Cyan -NoNewline
      Write-Host $Message -ForegroundColor Gray
    }
  }
}

function Get-SysRegDir {
  $win = Get-ST2WinDir
  $wow = Join-Path $win 'SysWOW64'
  if (Test-Path -LiteralPath $wow) { return $wow }
  return (Join-Path $win 'System32')
}

function Get-RegAsmPath {
  $win = Get-ST2WinDir
  $candidates = @(
    (Join-Path $win 'Microsoft.NET\Framework\v4.0.30319\RegAsm.exe')
    (Join-Path $win 'Microsoft.NET\Framework64\v4.0.30319\RegAsm.exe')
    (Join-Path $win 'Microsoft.NET\Framework\v2.0.50727\RegAsm.exe')
  )
  foreach ($p in $candidates) {
    if (Test-Path -LiteralPath $p) { return $p }
  }
  return $null
}

function Get-EflexWebInfo {
  # Elige la carpeta EflexWeb con mas DLL esperadas. No asume Program Files (x86):
  # prioriza la ruta del sistema (Ruta a las DLL) y, ante empate, la primera candidata.
  $expected = @()
  foreach ($t in (@($script:TlbPrincipal) + @($script:TlbComplementarias))) { $expected += [string]$t.Dll }

  $cands = New-Object System.Collections.Generic.List[string]

  # 1) Pista del registro Bejerman (cualquier propiedad que mencione eflex)
  $regHint = $null
  try { $regHint = Get-BejermanRegValue -PreferredName 'Ruta EflexWeb' -NameHints @('(?i)eflex') } catch { }
  if ($regHint) {
    $h = ([string]$regHint).Trim().Trim('"').TrimEnd('\')
    if ($h) { $cands.Add($h) }
  }

  # 2) Ruta del sistema y su carpeta padre
  $bases = New-Object System.Collections.Generic.List[string]
  if ($script:RutaSB) {
    $bases.Add($script:RutaSB)
    $par = $null
    try { $par = Split-Path -Path $script:RutaSB -Parent } catch { }
    if ($par) { $bases.Add($par) }
  }
  foreach ($b in $bases) {
    foreach ($n in @('EflexWeb', 'Eflexweb')) { $cands.Add((Join-Path $b $n)) }
  }

  # 3) Ubicaciones tipicas (Program Files, Program Files (x86), raiz de cada disco fijo)
  $roots = New-Object System.Collections.Generic.List[string]
  foreach ($pf in @($env:ProgramFiles, ${env:ProgramFiles(x86)})) {
    if ($pf) { $roots.Add((Join-Path $pf 'SistemasBejermanSQL')) }
  }
  try {
    foreach ($d in [System.IO.DriveInfo]::GetDrives()) {
      if ($d.DriveType -eq 'Fixed') {
        $roots.Add((Join-Path $d.Name 'SistemasBejermanSQL'))
        $roots.Add((Join-Path $d.Name 'Program Files\SistemasBejermanSQL'))
        $roots.Add((Join-Path $d.Name 'Program Files (x86)\SistemasBejermanSQL'))
      }
    }
  } catch { }
  foreach ($r in $roots) {
    foreach ($n in @('EflexWeb', 'Eflexweb')) { $cands.Add((Join-Path $r $n)) }
  }

  $seen = @{}
  $infos = New-Object System.Collections.Generic.List[object]
  foreach ($c in $cands) {
    if ([string]::IsNullOrWhiteSpace($c)) { continue }
    if ($seen.ContainsKey($c)) { continue }
    $seen[$c] = $true
    if (-not (Test-Path -LiteralPath $c -PathType Container -ErrorAction SilentlyContinue)) { continue }
    $score = 0
    foreach ($e in $expected) {
      if (Test-Path -LiteralPath (Join-Path $c $e) -ErrorAction SilentlyContinue) { $score++ }
    }
    $infos.Add([pscustomobject]@{ Dir = $c; Score = $score })
    Write-ST2Log ("EflexWeb candidata: {0} dll_esperadas={1}/{2}" -f $c, $score, $expected.Count)
  }

  if ($infos.Count -eq 0) {
    Write-ST2Log 'EflexWeb: no se encontro ninguna carpeta candidata' 'ERROR'
    return [pscustomobject]@{ Dir = $null; Score = 0; Total = $expected.Count; Others = @() }
  }

  $best = $null
  foreach ($i in $infos) {
    if ($null -eq $best -or $i.Score -gt $best.Score) { $best = $i }
  }
  $others = @()
  foreach ($i in $infos) {
    if ($i.Score -gt 0 -and $i.Dir -ne $best.Dir) { $others += $i.Dir }
  }
  Write-ST2Log ("EflexWeb elegida: {0} ({1}/{2}); otras con DLL: {3}" -f $best.Dir, $best.Score, $expected.Count, ($others -join ' ; '))
  return [pscustomobject]@{ Dir = $best.Dir; Score = $best.Score; Total = $expected.Count; Others = @($others) }
}

function Get-EflexWebDir {
  $info = Get-EflexWebInfo
  return $info.Dir
}

function Find-ST2StaleCodeBase {
  # Registros COM (InprocServer32\CodeBase, vistas 32 y 64 bits) de estas DLL que apuntan a OTRA carpeta.
  param(
    [string[]]$DllNames = @(),
    [Parameter(Mandatory)][string]$ExpectedDir
  )
  $res = New-Object System.Collections.Generic.List[string]
  $wanted = @{}
  foreach ($n in $DllNames) { $wanted[$n.ToLowerInvariant()] = $true }
  $exp = $ExpectedDir.TrimEnd('\')
  $seen = @{}

  foreach ($view in @('Registry32', 'Registry64')) {
    $hklm = $null
    $clsid = $null
    try {
      $hklm = [Microsoft.Win32.RegistryKey]::OpenBaseKey([Microsoft.Win32.RegistryHive]::LocalMachine, [Microsoft.Win32.RegistryView]$view)
      $clsid = $hklm.OpenSubKey('SOFTWARE\Classes\CLSID')
      if ($null -eq $clsid) { continue }
      foreach ($name in $clsid.GetSubKeyNames()) {
        $ips = $null
        try {
          $ips = $clsid.OpenSubKey($name + '\InprocServer32')
          if ($null -eq $ips) { continue }
          $codebases = New-Object System.Collections.Generic.List[string]
          $v = $ips.GetValue('CodeBase')
          if ($v) { $codebases.Add([string]$v) }
          foreach ($sn in $ips.GetSubKeyNames()) {
            $sk = $ips.OpenSubKey($sn)
            if ($null -ne $sk) {
              try {
                $v2 = $sk.GetValue('CodeBase')
                if ($v2) { $codebases.Add([string]$v2) }
              } finally { $sk.Close() }
            }
          }
          foreach ($cb in $codebases) {
            $local = $cb
            try { if ($cb -match '^(?i)file:') { $local = ([Uri]$cb).LocalPath } } catch { }
            $leaf = [System.IO.Path]::GetFileName($local)
            if ([string]::IsNullOrEmpty($leaf) -or -not $wanted.ContainsKey($leaf)) { continue }
            $folder = [System.IO.Path]::GetDirectoryName($local)
            if ($folder -and ($folder.TrimEnd('\') -ine $exp)) {
              $line = '{0} -> {1}' -f $leaf, $folder
              if (-not $seen.ContainsKey($line)) { $seen[$line] = $true; $res.Add($line) }
            }
          }
        } catch {
        } finally {
          if ($null -ne $ips) { $ips.Close() }
        }
      }
    } catch {
      Write-ST2Log ("Find-ST2StaleCodeBase vista {0}: {1}" -f $view, $_.Exception.Message) 'OBS'
    } finally {
      if ($null -ne $clsid) { $clsid.Close() }
      if ($null -ne $hklm) { $hklm.Close() }
    }
  }
  return @($res)
}

function Get-AssemblyLoadHint {
  param([Parameter(Mandatory)][string]$DllPath)
  # Intenta cargar la DLL para detectar dependencias faltantes (mensaje util)
  try {
    $bytes = [System.IO.File]::ReadAllBytes($DllPath)
    [void][System.Reflection.Assembly]::ReflectionOnlyLoad($bytes)
    return $null
  } catch {
    $m = $_.Exception.Message
    if ($_.Exception.InnerException) { $m = ($m + ' | ' + $_.Exception.InnerException.Message) }
    if ($m.Length -gt 240) { $m = $m.Substring(0, 240) }
    return $m
  }
}

function Invoke-RegAsm {
  param(
    [Parameter(Mandatory)][string]$DllPath,
    [Parameter(Mandatory)][string]$TlbName,
    [string]$RegAsmPath = $null
  )
  # Devuelve: 0=OK, otro=fallo. Detalle en $script:LastRegAsmDetail
  $script:LastRegAsmDetail = ''
  if (-not $RegAsmPath) { $RegAsmPath = Get-RegAsmPath }
  if (-not $RegAsmPath) {
    $script:LastRegAsmDetail = 'RegAsm.exe no encontrado'
    return 1
  }
  if (-not (Test-Path -LiteralPath $DllPath)) {
    $script:LastRegAsmDetail = 'DLL no existe'
    return 2
  }

  $workDir = Split-Path -Parent $DllPath
  $leaf = Split-Path $DllPath -Leaf

  # Probar x86 y, si falla por imagen/bitness, x64
  $regAsmList = New-Object System.Collections.Generic.List[string]
  [void]$regAsmList.Add($RegAsmPath)
  $win = Get-ST2WinDir
  $alt = if ($RegAsmPath -match 'Framework64') {
    (Join-Path $win 'Microsoft.NET\Framework\v4.0.30319\RegAsm.exe')
  } else {
    (Join-Path $win 'Microsoft.NET\Framework64\v4.0.30319\RegAsm.exe')
  }
  if ((Test-Path -LiteralPath $alt) -and ($alt -ne $RegAsmPath)) { [void]$regAsmList.Add($alt) }

  $lastText = ''
  $lastCode = 1

  foreach ($ra in $regAsmList) {
    try {
      $psi = New-Object System.Diagnostics.ProcessStartInfo
      $psi.FileName = $ra
      $psi.Arguments = ('"{0}" /tlb:{1} /codebase /nologo' -f $DllPath, $TlbName)
      $psi.WorkingDirectory = $workDir
      $psi.UseShellExecute = $false
      $psi.RedirectStandardOutput = $true
      $psi.RedirectStandardError = $true
      $psi.CreateNoWindow = $true
      try {
        $psi.StandardOutputEncoding = [System.Text.Encoding]::Default
        $psi.StandardErrorEncoding = [System.Text.Encoding]::Default
      } catch { }

      $proc = New-Object System.Diagnostics.Process
      $proc.StartInfo = $psi
      [void]$proc.Start()
      $stdout = $proc.StandardOutput.ReadToEnd()
      $stderr = $proc.StandardError.ReadToEnd()
      $proc.WaitForExit()
      $code = [int]$proc.ExitCode
      $text = (@($stdout, $stderr) | Where-Object { $_ -and $_.ToString().Trim() }) -join ' '
      $text = ($text -replace '\s+', ' ').Trim()
      $lastText = $text
      $lastCode = $code

      $okMsg = $text -match '(?i)Types registered successfully|tipos registrados|registered successfully'
      # Warning RA0000 de /codebase sin firma: no es fallo
      $hasError = $text -match '(?i)\berror\s+RA\d+'
      $warnOnly = ($text -match '(?i)warning\s+RA0000') -and -not $hasError

      if ($code -eq 0 -or $okMsg -or $warnOnly) {
        Write-ST2Log ("RegAsm OK: {0} -> {1} via {2}" -f $leaf, $TlbName, $ra) $(if ($warnOnly) { 'WARN' } else { 'OK' })
        $script:LastRegAsmDetail = 'OK'
        return 0
      }

      # No exporta TLB / sin tipos COM: omitir (no es error de campo)
      if ($text -match '(?i)(error\s+RA0000).{0,80}(export|type library|biblioteca de tipos|no se pued|does not contain|no contiene|no public types)') {
        $script:LastRegAsmDetail = 'OMITIDO: sin tipos COM para TLB'
        Write-ST2Log ("RegAsm omitido (no COM/TLB): {0}" -f $leaf) 'INFO'
        return 10
      }

      # Si el error es de formato/bitness, probar el otro RegAsm
      if ($text -match '(?i)BadImageFormatException|incorrect format|formato incorrecto|32-bit|64-bit') {
        Write-ST2Log ("RegAsm bitness fail con {0}: {1}" -f $ra, $text) 'INFO'
        continue
      }

      break
    } catch {
      $lastText = $_.Exception.Message
      $lastCode = 1
      Write-ST2Log ("RegAsm exception con {0}: {1}" -f $ra, $lastText) 'ERROR'
    }
  }

  # Limpiar warnings RA0000 del detalle (no aportan en campo)
  $clean = $lastText
  if ($clean) {
    $clean = [regex]::Replace($clean, '(?i)RegAsm\s*:\s*warning\s+RA0000\s*:[^R]*(?=RegAsm\s*:|$)', '')
    $clean = ($clean -replace '\s+', ' ').Trim()
  }
  if ($clean -match '(?i)(error\s+RA0000).{0,80}(export|type library|biblioteca de tipos|no se pued|does not contain|no contiene)') {
    $script:LastRegAsmDetail = 'OMITIDO: sin tipos COM para TLB'
    Write-ST2Log ("RegAsm omitido (no COM/TLB): {0}" -f $leaf) 'INFO'
    return 10
  }

  $hint = Get-AssemblyLoadHint -DllPath $DllPath
  $detail = if ($clean) { $clean } else { ('exit={0} (sin mensaje de RegAsm)' -f $lastCode) }
  if ($hint) { $detail = ($detail + ' | Carga: ' + $hint) }
  if ($detail.Length -gt 220) { $detail = $detail.Substring(0, 220) + '...' }
  $script:LastRegAsmDetail = $detail
  Write-ST2Log ("RegAsm fail: {0} tlb={1} code={2} :: {3}" -f $leaf, $TlbName, $lastCode, $detail) 'ERROR'
  return $lastCode
}

# Bejerman es 32-bit: siempre SysWOW64\regsvr32 en Windows x64
function Get-RegSvr32Path {
  $win = Get-ST2WinDir
  $wow = Join-Path $win 'SysWOW64\regsvr32.exe'
  if (Test-Path -LiteralPath $wow) { return $wow }
  return (Join-Path $win 'System32\regsvr32.exe')
}

function Invoke-RegSvr32 {
  param(
    [Parameter(Mandatory)][string]$TargetPath
  )
  if (-not (Test-Path -LiteralPath $TargetPath)) { return 9 }
  $regsvr = Get-RegSvr32Path
  # Invocacion directa: Start-Process distorsionaba exit codes (code=3 sistematico)
  $prev = $ErrorActionPreference
  $ErrorActionPreference = 'Continue'
  try {
    & $regsvr /s $TargetPath | Out-Null
    if ($null -eq $LASTEXITCODE) { return 0 }
    return [int]$LASTEXITCODE
  } catch {
    return 1
  } finally {
    $ErrorActionPreference = $prev
  }
}

function Invoke-SilentProcess {
  param(
    [Parameter(Mandatory)][string]$FilePath,
    [string[]]$ArgumentList = @(),
    [string]$WorkingDirectory = $null
  )
  $psi = @{
    FilePath    = $FilePath
    Wait        = $true
    PassThru    = $true
    WindowStyle = 'Hidden'
  }
  if ($ArgumentList.Count -gt 0) { $psi['ArgumentList'] = $ArgumentList }
  if ($WorkingDirectory) { $psi['WorkingDirectory'] = $WorkingDirectory }
  try {
    $p = Start-Process @psi
    if ($null -eq $p.ExitCode) { return 0 }
    return $p.ExitCode
  } catch {
    return 1
  }
}

# icacls/netsh: invocacion directa (Start-Process falla con rutas con espacios)
function Invoke-IcaclsGrant {
  param(
    [Parameter(Mandatory)][string]$Path,
    [Parameter(Mandatory)][string]$Identity
  )
  # Identity: nombre o SID con prefijo * (ej. *S-1-1-0 = Everyone, independiente del idioma).
  # /C = seguir ante errores de archivos puntuales (en uso, sin permiso).
  $prev = $ErrorActionPreference
  $ErrorActionPreference = 'Continue'
  try {
    $out = @(& icacls.exe $Path /grant "${Identity}:(OI)(CI)F" /T /C 2>&1)
    $code = if ($null -eq $LASTEXITCODE) { 0 } else { [int]$LASTEXITCODE }
    # Ultima linea con dos numeros = resumen "procesados N; fallidos M" (cualquier idioma)
    $okN = -1
    $failN = -1
    $summary = $out | ForEach-Object { [string]$_ } | Where-Object { $_ -match '\d+\D+\d+' } | Select-Object -Last 1
    if ($summary) {
      $nums = [regex]::Matches($summary, '\d+')
      if ($nums.Count -ge 2) { $okN = [int]$nums[0].Value; $failN = [int]$nums[1].Value }
    }
    Write-ST2Log ("icacls {0} exit={1} procesados={2} fallidos={3}" -f $Identity, $code, $okN, $failN) 'INFO'
    if ($code -ne 0 -and $okN -gt 0) {
      Write-ST2Log ("icacls: exit={0} pero hubo archivos procesados (fallidos={1}); se considera aplicado" -f $code, $failN) 'OBS'
      return 0
    }
    return $code
  } catch {
    return 1
  } finally {
    $ErrorActionPreference = $prev
  }
}

function Grant-RegistryTreeEveryone {
  param(
    [Parameter(Mandatory)][Microsoft.Win32.RegistryKey]$Key,
    [Parameter(Mandatory)][System.Security.Principal.SecurityIdentifier]$Sid
  )
  $ok = 0
  $fail = 0
  try {
    $acl = $Key.GetAccessControl()
    $rule = New-Object System.Security.AccessControl.RegistryAccessRule(
      $Sid,
      [System.Security.AccessControl.RegistryRights]::FullControl,
      [System.Security.AccessControl.InheritanceFlags]::ContainerInherit,
      [System.Security.AccessControl.PropagationFlags]::None,
      [System.Security.AccessControl.AccessControlType]::Allow
    )
    $acl.SetAccessRule($rule)
    $Key.SetAccessControl($acl)
    $ok++
  } catch {
    $fail++
  }

  $names = @()
  try { $names = @($Key.GetSubKeyNames()) } catch { $names = @() }
  foreach ($name in $names) {
    $sub = $null
    try {
      $sub = $Key.OpenSubKey($name, $true)
      if ($null -eq $sub) { continue }
      $r = Grant-RegistryTreeEveryone -Key $sub -Sid $Sid
      $ok += $r.Ok
      $fail += $r.Fail
    } catch {
      $fail++
    } finally {
      if ($sub) { try { $sub.Close() } catch { } }
    }
  }
  return @{ Ok = $ok; Fail = $fail }
}

function Grant-BejermanRegistryEveryone {
  # Un solo SID (S-1-1-0 = Everyone/Todos). Sin Get-Acl (rompe en WOW6432Node y spamea la consola).
  $prev = $ErrorActionPreference
  $ErrorActionPreference = 'SilentlyContinue'
  $sid = New-Object System.Security.Principal.SecurityIdentifier('S-1-1-0')
  $subKeys = @(
    'SOFTWARE\WOW6432Node\Sistemas Bejerman'
    'SOFTWARE\Sistemas Bejerman'
  )
  $anyKey = $false
  $totalOk = 0
  $totalFail = 0

  try {
    foreach ($sub in $subKeys) {
      $key = $null
      try {
        $key = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey($sub, $true)
      } catch {
        $key = $null
      }
      if ($null -eq $key) {
        Write-ST2Log ("Reg ACL skip (ausente o sin acceso): HKLM\{0}" -f $sub) 'INFO'
        continue
      }
      $anyKey = $true
      try {
        $r = Grant-RegistryTreeEveryone -Key $key -Sid $sid
        $totalOk += [int]$r.Ok
        $totalFail += [int]$r.Fail
        Write-ST2Log ("Reg ACL HKLM\{0}: ok={1} fail={2}" -f $sub, $r.Ok, $r.Fail) $(if ($r.Ok -gt 0) { 'OK' } else { 'OBS' })
      } catch {
        Write-ST2Log ("Reg ACL exception HKLM\{0}: {1}" -f $sub, $_.Exception.Message) 'OBS'
      } finally {
        try { $key.Close() } catch { }
      }
    }
  } finally {
    $ErrorActionPreference = $prev
  }

  if (-not $anyKey) { return 2 }
  if ($totalOk -gt 0) { return 0 }
  return 1
}

function Invoke-NetshFirewall {
  param(
    [Parameter(Mandatory)][ValidateSet('delete', 'add')][string]$Action,
    [Parameter(Mandatory)][string]$RuleName,
    [string]$ProgramPath = ''
  )
  $prev = $ErrorActionPreference
  $ErrorActionPreference = 'Continue'
  try {
    if ($Action -eq 'delete') {
      & netsh.exe advfirewall firewall delete rule "name=$RuleName" 2>&1 | Out-Null
    } else {
      & netsh.exe advfirewall firewall add rule "name=$RuleName" dir=in action=allow "program=$ProgramPath" enable=yes 2>&1 | Out-Null
    }
    if ($null -eq $LASTEXITCODE) { return 0 }
    return [int]$LASTEXITCODE
  } catch {
    return 1
  } finally {
    $ErrorActionPreference = $prev
  }
}
#endregion

#region Deteccion de rutas
function Normalize-BejermanPath {
  param([string]$PathValue)
  if ([string]::IsNullOrWhiteSpace($PathValue)) { return $null }
  $p = $PathValue.Trim().Trim('"').TrimEnd('\')
  if ([string]::IsNullOrWhiteSpace($p)) { return $null }
  if (Test-Path -LiteralPath $p -PathType Leaf -ErrorAction SilentlyContinue) {
    $p = Split-Path $p -Parent
  }
  $leaf = Split-Path $p -Leaf
  if ($leaf -match '^(?i)dll$') {
    $p = Split-Path $p -Parent
  }
  if (Test-Path -LiteralPath $p -PathType Container -ErrorAction SilentlyContinue) {
    return $p
  }
  return $null
}

function Test-ST2SafeInstallPath {
  # Red de seguridad: sobre esta ruta se aplican icacls /T y registros. Nunca raiz de unidad ni carpetas del sistema.
  param([string]$Path)
  if ([string]::IsNullOrWhiteSpace($Path)) { return $false }
  $p = $Path.Trim().TrimEnd('\')
  if ($p -match '^[A-Za-z]:$') { return $false }
  if ($p -match '^\\\\[^\\]+(\\[^\\]+)?$') { return $false }
  $win = Get-ST2WinDir
  if ($p -ieq $win -or $p -like ($win + '\*')) { return $false }
  $blocked = New-Object System.Collections.Generic.List[string]
  foreach ($b in @($env:ProgramFiles, ${env:ProgramFiles(x86)}, $env:ProgramData, $env:USERPROFILE, ($env:SystemDrive + '\Users'))) {
    if (-not [string]::IsNullOrWhiteSpace($b)) { $blocked.Add($b.TrimEnd('\')) }
  }
  foreach ($b in $blocked) {
    if ($p -ieq $b) { return $false }
  }
  return $true
}

function Get-BejermanRegValue {
  param(
    [Parameter(Mandatory)][string]$PreferredName,
    [string[]]$NameHints = @()
  )
  $keys = @(
    'HKLM:\SOFTWARE\WOW6432Node\Sistemas Bejerman'
    'HKLM:\SOFTWARE\Sistemas Bejerman'
  )
  foreach ($key in $keys) {
    if (-not (Test-Path -LiteralPath $key)) {
      Write-ST2Log ("Reg key ausente: {0}" -f $key) 'OBS'
      continue
    }
    try {
      $item = Get-ItemProperty -LiteralPath $key -ErrorAction Stop
      Write-ST2Log ("Reg key leida: {0}" -f $key)

      if ($null -ne $item.$PreferredName -and -not [string]::IsNullOrWhiteSpace([string]$item.$PreferredName)) {
        Write-ST2Log ("Propiedad exacta '{0}' en {1}" -f $PreferredName, $key)
        return [string]$item.$PreferredName
      }

      $exact = $item.PSObject.Properties |
        Where-Object { $_.MemberType -eq 'NoteProperty' -and $_.Name -ieq $PreferredName } |
        Select-Object -First 1
      if ($exact -and -not [string]::IsNullOrWhiteSpace([string]$exact.Value)) {
        Write-ST2Log ("Propiedad case-insensitive '{0}' en {1}" -f $exact.Name, $key)
        return [string]$exact.Value
      }

      foreach ($hint in $NameHints) {
        $fuzzy = $item.PSObject.Properties |
          Where-Object { $_.MemberType -eq 'NoteProperty' -and $_.Name -match $hint } |
          Select-Object -First 1
        if ($fuzzy -and -not [string]::IsNullOrWhiteSpace([string]$fuzzy.Value)) {
          Write-ST2Log ("Propiedad por hint '{0}' => '{1}' en {2}" -f $hint, $fuzzy.Name, $key)
          return [string]$fuzzy.Value
        }
      }
    } catch {
      Write-ST2Log ("Error leyendo {0}: {1}" -f $key, $_.Exception.Message) 'OBS'
    }
  }
  return $null
}

function Get-RutaSB {
  $fromReg = Get-BejermanRegValue -PreferredName 'Ruta a las DLL' -NameHints @(
    '(?i)ruta.*dll'
    '(?i)dll.*ruta'
    '(?i)ruta.*sistema'
    '(?i)ruta.*instalacion'
  )
  $candidates = New-Object System.Collections.Generic.List[string]
  if ($fromReg) { $candidates.Add($fromReg) }
  foreach ($fb in @(
      'C:\Program Files (x86)\SistemasBejermanSQL'
      'C:\Program Files\SistemasBejermanSQL'
      'C:\SistemasBejermanSQL'
      'D:\Program Files (x86)\SistemasBejermanSQL'
      'D:\SistemasBejermanSQL'
    )) {
    $candidates.Add($fb)
  }

  foreach ($c in $candidates) {
    $n = Normalize-BejermanPath -PathValue $c
    if ($n -and -not (Test-ST2SafeInstallPath -Path $n)) {
      Write-ST2Log ("RutaSB rechazada (raiz de unidad o carpeta del sistema): {0}" -f $n) 'ERROR'
      continue
    }
    if ($n) {
      $script:RutaSBOrigen = if ($fromReg -and $c -eq $fromReg) { 'registro' } else { 'ruta tipica (no vino del registro)' }
      Write-ST2Log ("RutaSB OK: {0} origen={1}" -f $n, $script:RutaSBOrigen)
      return $n
    }
    Write-ST2Log ("RutaSB candidata invalida: {0}" -f $c) 'OBS'
  }
  return $null
}

function Get-RutaUpdates {
  # Siempre desde HKLM\...\Sistemas Bejerman -> "Ruta Instalador" (apunta a UPDATES)
  $fromReg = Get-BejermanRegValue -PreferredName 'Ruta Instalador' -NameHints @(
    '(?i)^ruta\s*instalador$'
    '(?i)ruta.*instal'
    '(?i)instalador'
  )
  if (-not $fromReg) { return $null }
  $p = $fromReg.Trim().Trim('"').TrimEnd('\')
  # Si el valor apunta al padre, entrar a UPDATES
  if ((Split-Path $p -Leaf) -notmatch '^(?i)updates$' -and (Test-Path -LiteralPath (Join-Path $p 'UPDATES'))) {
    $p = Join-Path $p 'UPDATES'
  }
  if (Test-Path -LiteralPath $p) { return $p }
  return $null
}
#endregion

#region Home / Menus
function Show-Home {
  Clear-Host
  Write-BannerAscii
  Write-Host ''
  $w = Get-ConsoleWidth
  Write-HostFit -Text (Get-CenteredLine -Text ("Bienvenido, {0}!" -f $env:USERNAME) -Width $w) -ForegroundColor Yellow
  Write-Host ''
  $adminTxt = if (Test-IsAdministrator) { 'SI' } else { 'NO' }
  Write-HostFit -Text (Get-CenteredLine -Text ("Admin: {0}" -f $adminTxt) -Width $w) -ForegroundColor DarkGray
  Write-Host ''
  Write-HostFit -Text (Get-CenteredLine -Text 'Ruta del sistema:' -Width $w) -ForegroundColor Gray
  if ($script:RutaSB) {
    Write-HostFit -Text (Get-CenteredLine -Text $script:RutaSB -Width $w) -ForegroundColor Green
    if ($script:RutaSBOrigen) {
      $origenColor = if ($script:RutaSBOrigen -eq 'registro') { 'DarkGray' } else { 'Yellow' }
      Write-HostFit -Text (Get-CenteredLine -Text ('(origen: {0})' -f $script:RutaSBOrigen) -Width $w) -ForegroundColor $origenColor
    }
  } else {
    Write-HostFit -Text (Get-CenteredLine -Text '(no detectada)' -Width $w) -ForegroundColor Yellow
  }
  Write-Host ''
  $sep = ('-' * [Math]::Min(56, [Math]::Max(20, $w - 10)))
  Write-HostFit -Text (Get-CenteredLine -Text $sep -Width $w) -ForegroundColor DarkGray
  Write-HostFit -Text (Get-CenteredLine -Text 'Para continuar, presione ENTER...' -Width $w) -ForegroundColor Gray
  Write-HostFit -Text (Get-CenteredLine -Text $sep -Width $w) -ForegroundColor DarkGray
  Fit-ConsoleToContent -ExtraLines 3 -MinHeight 20
  [void](Read-Host)
}

function Show-MainMenu {
  while ($true) {
    Write-MenuBox -Title 'MENU PRINCIPAL' -Items @(
      '1 - Verificar planilla tecnica'
      '2 - Registracion y Desregistracion'
      '3 - Herramientas TEC'
      '4 - Ver resumen / informe de sesion'
      '5 - Salir'
    )
    $menu = Read-MenuOption
    switch ($menu) {
      '1' { Invoke-PlanillaTecnica }
      '2' { Show-RegistracionMenu }
      '3' { Show-HerramientasMenu }
      '4' { Show-SessionLogReport; Ask-ExitOrContinue }
      '5' { Write-ST2Log 'Session end (menu salir)'; exit 0 }
      default { continue }
    }
  }
}

function Show-RegistracionMenu {
  while ($true) {
    Write-MenuBox -Title 'MENU REGISTRACION Y DESREGISTRACION' -Items @(
      '1 - Finalizar procesos del sistema'
      '1.5 - Finalizar procesos (sesion actual)'
      '2 - Registrar DLLs'
      '3 - Registrar Crystal Reports'
      '4 - Registrar QR en Rojo'
      '5 - Registrar TLB (SJ y FLEX)'
      '6 - Registrar DCUBE'
      '7 - Menu Principal'
    )
    $menu = Read-MenuOption
    switch ($menu) {
      '1' { Invoke-CerrarBejerman -Scope System; Ask-ExitOrContinue }
      '1.5' { Invoke-CerrarBejerman -Scope Session; Ask-ExitOrContinue }
      '2' { Invoke-RegistrarDlls; Ask-ExitOrContinue }
      '3' { Invoke-RegistrarCrystal; Ask-ExitOrContinue }
      '4' { Invoke-RegistrarQrEnRojo; Ask-ExitOrContinue }
      '5' { Invoke-RegistrarTlb; Ask-ExitOrContinue }
      '6' { Invoke-RegistrarDcube; Ask-ExitOrContinue }
      '7' { return }
      default { continue }
    }
  }
}

function Show-HerramientasMenu {
  while ($true) {
    Write-MenuBox -Title 'MENU HERRAMIENTAS TEC' -Items @(
      '1 - Desactivar DEP'
      '2 - Comparar fechas entre UPDATES & Local'
      '3 - Buscar archivos renombrados'
      '4 - Quitar compatibilidad a ejecutables'
      '5 - Mostrar Unidades de RED en Bejerman'
      '6 - Lentitud Talonarios de RDP'
      '7 - Lentitud al Emitir/Imprimir en RDP'
      '8 - Inventario fechas y versiones (LOCAL)'
      '9 - Reactivar DEP (OptIn)'
      '10 - Menu Principal'
    )
    $menu = Read-MenuOption
    switch ($menu) {
      '1' { Invoke-SetDep -Mode AlwaysOff; Ask-ExitOrContinue }
      '2' { Invoke-CompararUpdatesFechas; Ask-ExitOrContinue }
      '3' { Invoke-BuscarRenombrados; Ask-ExitOrContinue }
      '4' { Invoke-QuitarCompatibilidad; Ask-ExitOrContinue }
      '5' { Invoke-MostrarUnidadesRed; Ask-ExitOrContinue }
      '6' { Invoke-FixLentitudTalonariosRdp; Ask-ExitOrContinue }
      '7' { Invoke-FixLentitudImpresionTerminalServer; Ask-ExitOrContinue }
      '8' { Invoke-ExportarInventarioLocal; Ask-ExitOrContinue }
      '9' { Invoke-SetDep -Mode OptIn; Ask-ExitOrContinue }
      '10' { return }
      default { continue }
    }
  }
}

function Show-SessionLogReport {
  Clear-Host
  Expand-ConsoleForWork
  $ok = Update-SessionReportFile
  $text = Build-SessionReportText
  foreach ($line in ($text -split '\r?\n')) {
    if ($line -match '^={3,}|^-{3,}') {
      Write-Host $line -ForegroundColor DarkCyan
    } elseif ($line -match '^\d+\. ') {
      Write-Host $line -ForegroundColor White
    } elseif ($line -match 'Problemas|errores') {
      Write-Host $line -ForegroundColor Red
    } elseif ($line -match 'Omitidos|observaciones') {
      Write-Host $line -ForegroundColor Yellow
    } elseif ($line -match 'Finalizo correctamente') {
      Write-Host $line -ForegroundColor Green
    } else {
      Write-Host $line
    }
  }
  Write-Host ''
  $showPath = $script:ReportPathStable
  if (-not $showPath) { $showPath = $script:ReportPath }
  if ($showPath -and (Test-Path -LiteralPath $showPath)) {
    $len = (Get-Item -LiteralPath $showPath).Length
    Write-Host ('Informe TXT: {0}  ({1} bytes)' -f $showPath, $len) -ForegroundColor Cyan
    if (-not $ok -or $len -lt 20) {
      Write-Host 'AVISO: el archivo parece vacio o no se pudo actualizar.' -ForegroundColor Yellow
    }
  } else {
    Write-Host 'No se encontro el archivo de informe TXT.' -ForegroundColor Yellow
  }
  Write-Host ''
  if ($showPath -and (Test-Path -LiteralPath $showPath)) {
    if (Ask-YesNo 'Abrir el informe TXT con el Bloc de notas?') {
      Start-Process -FilePath 'notepad.exe' -ArgumentList $showPath
    }
  } elseif ($script:LogDir -and (Test-Path -LiteralPath $script:LogDir)) {
    if (Ask-YesNo 'Abrir carpeta de informes ST2 en el Explorador?') {
      Start-Process -FilePath 'explorer.exe' -ArgumentList $script:LogDir
    }
  }
}
#endregion

#region Planilla tecnica
function Invoke-PlanillaTecnica {
  Clear-Host
  Expand-ConsoleForWork
  Write-RoutineHeader -Title 'VERIFICAR PLANILLA TECNICA'

  if (-not (Confirm-Action -Title 'La planilla tecnica va a aplicar estos cambios:' -Warnings @(
      'Permisos completos sobre la carpeta del sistema y registro Sistemas Bejerman (Todos / Everyone)'
      'Desactiva el Control de cuentas de usuario (UAC): requiere reiniciar el equipo'
      'Compatibilidad para ejecutar como administrador los ejecutables del sistema'
      'Ajuste de conectividad para programas del sistema'
      'Configuracion Regional Argentina (es-AR) para el usuario de la sesion'
      'Configuracion de ODBC'
      'Antes de aplicar se guarda un respaldo .reg de las claves tocadas (carpeta ST2 en TEMP)'
    ))) {
    Write-Host ''
    Write-Host 'Planilla cancelada por el usuario.' -ForegroundColor Yellow
    Write-ST2Log 'Planilla tecnica cancelada'
    Ask-ExitOrContinue
    return
  }

  Reset-StepCounters
  Write-Host ''

  # Usuario de la sesion (con elevacion HKCU seria el del admin) y respaldo previo
  $target = Get-TargetUserRegistryRoot
  $intl = Join-Path $target.Root 'Control Panel\International'
  $bkFiles = @(Backup-ST2RegKeys -Tag 'planilla' -Keys @(
      'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'
      'HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\AppCompatFlags\Layers'
      (ConvertTo-RegExePath -PsPath $intl)
    ))
  if ($bkFiles.Count -gt 0) {
    Write-Host ('  Respaldo registro: {0} archivo(s) .reg en {1}' -f $bkFiles.Count, $script:LogDir) -ForegroundColor DarkGray
  }
  Write-Host ''

  # 1/5
  Write-Host '[1/5] Aplicando configuracion base del entorno...'
  Write-Host '      (los permisos de carpeta pueden demorar si la instalacion es grande)' -ForegroundColor DarkGray
  # SID S-1-1-0 (Everyone): una sola pasada, sin depender del idioma del SO
  $c1 = Invoke-IcaclsGrant -Path $script:RutaSB -Identity '*S-1-1-0'
  $cReg = Grant-BejermanRegistryEveryone
  $null = & reg.exe ADD 'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' /v EnableLUA /t REG_DWORD /d 0 /f 2>$null
  $regOk = ($LASTEXITCODE -eq 0)
  if ($c1 -ne 0) { Write-ST2Log ("icacls Everyone (S-1-1-0) fail code={0}" -f $c1) 'ERROR' }
  if ($cReg -eq 1) { Write-ST2Log 'Reg ACL Sistemas Bejerman: no se pudo aplicar (se continua).' 'OBS' }
  elseif ($cReg -eq 2) { Write-ST2Log 'Reg ACL: no hay clave Sistemas Bejerman en HKLM' 'INFO' }
  if (-not $regOk) { Write-ST2Log 'EnableLUA reg fail' 'ERROR' }
  # Carpeta: Everyone por SID. Registro: suave (OBS si falla; no tumba el paso).
  $aclOk = ($c1 -eq 0)
  $regAclOk = ($cReg -eq 0)
  $regAclSkip = ($cReg -eq 2)
  $realBaseErr = 0
  if (-not $aclOk) { $realBaseErr++ }
  if (-not $regOk) { $realBaseErr++ }
  if ($realBaseErr -gt 0) {
    Complete-Step -Status ERROR -Message 'Configuracion base con fallos.' -Detail ("carpeta_ok={0} regedit_ok={1} uac_ok={2}" -f $aclOk, $regAclOk, $regOk)
  } elseif ($cReg -eq 1) {
    Complete-Step -Status OBS -Message 'Configuracion base aplicada (registro Bejerman parcial o no aplicable).' -Detail ("carpeta_ok={0} regedit_ok={1} uac_ok={2}" -f $aclOk, $regAclOk, $regOk)
  } else {
    Complete-Step -Status OK -Message 'Configuracion base aplicada.' -Detail ("carpeta_ok={0} regedit_ok={1} uac_ok={2}" -f $aclOk, ($(if ($regAclSkip) { 'n/a' } else { $regAclOk })), $regOk)
  }

  # 2/5
  Write-Host '[2/5] Ajustando compatibilidad de ejecutables...'
  $compatOk = 0
  $compatErr = 0
  $compatMissing = 0
  $layerKey = 'HKLM:\Software\Microsoft\Windows NT\CurrentVersion\AppCompatFlags\Layers'
  if (-not (Test-Path -LiteralPath $layerKey)) {
    $null = New-Item -Path $layerKey -Force
  }
  foreach ($rel in $script:CompatExes) {
    $full = Join-Path $script:RutaSB $rel
    if (-not (Test-Path -LiteralPath $full)) {
      $compatMissing++
      Write-ST2Log ("Compat missing file: {0}" -f $full) 'OBS'
    }
    try {
      Set-ItemProperty -LiteralPath $layerKey -Name $full -Value 'RUNASADMIN' -Type String -Force -ErrorAction Stop
      $compatOk++
    } catch {
      $compatErr++
      Write-ST2Log ("Compat set fail: {0} :: {1}" -f $full, $_.Exception.Message) 'ERROR'
    }
  }
  if ($compatErr -gt 0) {
    Complete-Step -Status ERROR -Message 'Compatibilidad con errores de escritura.' -Detail ("ok={0} err={1}" -f $compatOk, $compatErr)
  } else {
    Complete-Step -Status OK -Message 'Compatibilidad de ejecutables aplicada.'
  }

  # 3/5
  Write-Host '[3/5] Actualizando reglas generales de conectividad...'
  $fwAddOk = 0
  $fwAddErr = 0
  $fwSkip = 0
  foreach ($rule in $script:FirewallPrograms) {
    $null = Invoke-NetshFirewall -Action delete -RuleName $rule.Name
  }
  foreach ($rule in $script:FirewallPrograms) {
    $prog = Join-Path $script:RutaSB $rule.Rel
    if (-not (Test-Path -LiteralPath $prog)) {
      $fwSkip++
      Write-ST2Log ("Firewall skip (no existe): {0}" -f $prog) 'OBS'
      continue
    }
    $code = Invoke-NetshFirewall -Action add -RuleName $rule.Name -ProgramPath $prog
    if ($code -eq 0) {
      $fwAddOk++
    } else {
      $fwAddErr++
      Write-ST2Log ("Firewall add fail: {0} code={1} prog={2}" -f $rule.Name, $code, $prog) 'ERROR'
    }
  }
  if ($fwAddErr -gt 0) {
    Complete-Step -Status ERROR -Message 'Firewall con fallos al agregar reglas.' -Detail ("ok={0} err={1}" -f $fwAddOk, $fwAddErr)
  } else {
    Complete-Step -Status OK -Message 'Reglas de firewall actualizadas.'
  }

  # 4/5
  Write-Host '[4/5] Configurando parametros regionales...'
  $regOkCount = 0
  $regErrCount = 0
  foreach ($kv in $script:RegionalSettings.GetEnumerator()) {
    try {
      Set-ItemProperty -LiteralPath $intl -Name $kv.Key -Value $kv.Value -Type String -Force -ErrorAction Stop
      $regOkCount++
    } catch {
      $regErrCount++
    }
  }
  if ($regErrCount -gt 0) {
    Complete-Step -Status OBS -Message 'Regionales parciales.' -Detail ("ok={0} err={1}" -f $regOkCount, $regErrCount)
  } else {
    Complete-Step -Status OK -Message 'Parametros regionales es-AR aplicados.' -Detail ("keys={0} user={1}" -f $regOkCount, $target.Account)
  }

  # 5/5
  Write-Host '[5/5] Abriendo administradores ODBC...'
  $odbcOpened = 0
  $win = Get-ST2WinDir
  $odbcWow = Join-Path $win 'SysWOW64\odbcad32.exe'
  $odbc32 = Join-Path $win 'System32\odbcad32.exe'
  if (Test-Path -LiteralPath $odbcWow) {
    Start-Process -FilePath $odbcWow -ErrorAction SilentlyContinue
    $odbcOpened++
  }
  if (Test-Path -LiteralPath $odbc32) {
    Start-Process -FilePath $odbc32 -ErrorAction SilentlyContinue
    $odbcOpened++
  }
  if ($odbcOpened -eq 0) {
    Complete-Step -Status OBS -Message 'No se encontro odbcad32.exe.'
  } else {
    Complete-Step -Status OK -Message 'Administradores ODBC abiertos.' -Detail ("count={0}" -f $odbcOpened)
  }

  if ($regOk) {
    Write-NoticeBox -Lines @(
      'Se desactivo UAC (EnableLUA=0). Hay que'
      'reiniciar el equipo para que tome el cambio.'
    )
  }

  Show-RoutineSummary -Title 'Planilla tecnica' `
    -Description 'Aplica permisos de carpeta y registro Sistemas Bejerman (Everyone), desactiva UAC (requiere reinicio), AppCompat, firewall, regionales (usuario de la sesion) y abre ODBC. Respaldo .reg previo en carpeta ST2 (TEMP). No toca DEP.'
  Ask-ExitOrContinue
}
#endregion

#region Registracion
function Invoke-RegistrarDlls {
  Clear-Host
  Expand-ConsoleForWork
  Write-RoutineHeader -Title 'REGISTRAR DLLS Y CONTROLES'
  Reset-StepCounters
  Write-ST2Log ("Using regsvr32: {0}" -f (Get-RegSvr32Path))

  $allFail = New-Object System.Collections.Generic.List[string]
  $allSkip = New-Object System.Collections.Generic.List[string]
  $totOk = 0; $totNoCom = 0; $totErr = 0; $totSkip = 0; $totLoad = 0

  Push-Location $script:RutaSB
  try {
    Write-Host '[1/3] Registrando DLLs en la carpeta de instalacion...' -ForegroundColor White
    $dlls = @(Get-ChildItem -LiteralPath $script:RutaSB -Filter '*.dll' -File -ErrorAction SilentlyContinue)
    if ($dlls.Count -eq 0) {
      Complete-Step -Status OBS -Message 'No se encontraron DLLs en la carpeta de instalacion.'
    } else {
      $r = Invoke-RegisterFiles -Files $dlls -Context 'DLL'
      $totOk += $r.Ok; $totNoCom += $r.NoCom; $totErr += $r.Err; $totSkip += $r.Skip; $totLoad += $r.Load
      foreach ($x in $r.FailList) { $allFail.Add($x) }
      foreach ($x in $r.LoadList) { $allFail.Add($x) }
      foreach ($x in $r.SkipList) { $allSkip.Add($x) }
      if ($r.Err -gt 0) {
        Complete-Step -Status ERROR -Message 'DLLs: hubo errores de registro.' -Detail ("ok={0} error={1} no_carga={2}" -f $r.Ok, $r.Err, $r.Load)
      } elseif ($r.Load -gt 0) {
        Complete-Step -Status OBS -Message 'DLLs: algunas no cargan (dependencia faltante?).' -Detail ("ok={0} no_carga={1}" -f $r.Ok, $r.Load)
      } else {
        Complete-Step -Status OK -Message 'DLLs registradas.'
      }
    }

    Write-Host '[2/3] Registrando controles OCX en la carpeta de instalacion...' -ForegroundColor White
    $ocxs = @(Get-ChildItem -LiteralPath $script:RutaSB -Filter '*.ocx' -File -ErrorAction SilentlyContinue)
    if ($ocxs.Count -eq 0) {
      Complete-Step -Status OBS -Message 'No se encontraron OCX en la carpeta de instalacion.'
    } else {
      $r = Invoke-RegisterFiles -Files $ocxs -Context 'OCX'
      $totOk += $r.Ok; $totNoCom += $r.NoCom; $totErr += $r.Err; $totSkip += $r.Skip; $totLoad += $r.Load
      foreach ($x in $r.FailList) { $allFail.Add($x) }
      foreach ($x in $r.LoadList) { $allFail.Add($x) }
      foreach ($x in $r.SkipList) { $allSkip.Add($x) }
      if ($r.Err -gt 0) {
        Complete-Step -Status ERROR -Message 'OCX: hubo errores de registro.' -Detail ("ok={0} error={1} no_carga={2}" -f $r.Ok, $r.Err, $r.Load)
      } elseif ($r.Load -gt 0) {
        Complete-Step -Status OBS -Message 'OCX: algunos no cargan (dependencia faltante?).' -Detail ("ok={0} no_carga={1}" -f $r.Ok, $r.Load)
      } else {
        Complete-Step -Status OK -Message 'OCX registrados.'
      }
    }

    Write-Host '[3/3] Registrando componentes base del sistema (solo DLL/OCX)...' -ForegroundColor White
    $sysDir = Get-SysRegDir
    $sysFiles = @()
    foreach ($name in $script:SysWowComponents) {
      $path = Join-Path $sysDir $name
      if (Test-Path -LiteralPath $path) {
        $sysFiles += Get-Item -LiteralPath $path
      } else {
        Write-ST2Log ("sys component missing: {0}" -f $path) 'INFO'
      }
    }
    if ($sysFiles.Count -eq 0) {
      Complete-Step -Status OBS -Message 'No se encontraron componentes de sistema a registrar.'
    } else {
      $r = Invoke-RegisterFiles -Files $sysFiles -Context 'SYS'
      $totOk += $r.Ok; $totNoCom += $r.NoCom; $totErr += $r.Err; $totSkip += $r.Skip; $totLoad += $r.Load
      foreach ($x in $r.FailList) { $allFail.Add($x) }
      foreach ($x in $r.LoadList) { $allFail.Add($x) }
      foreach ($x in $r.SkipList) { $allSkip.Add($x) }
      if ($r.Err -gt 0) {
        Complete-Step -Status ERROR -Message 'Componentes de sistema con fallos.' -Detail ("ok={0} error={1} no_carga={2}" -f $r.Ok, $r.Err, $r.Load)
      } elseif ($r.Load -gt 0) {
        Complete-Step -Status OBS -Message 'Componentes de sistema: algunos no cargan.' -Detail ("ok={0} no_carga={1}" -f $r.Ok, $r.Load)
      } else {
        Complete-Step -Status OK -Message 'Componentes de sistema registrados.'
      }
    }
  } finally {
    Pop-Location
  }

  Write-RoutineFooter -Title 'REGISTRO DE DLLS Y OCX COMPLETADO'
  $counts = @{ ok = $totOk; error = $totErr }
  if ($totNoCom -gt 0) { $counts['omitidas_no_COM'] = $totNoCom }
  if ($totSkip -gt 0) { $counts['omitidas_nombre'] = $totSkip }
  if ($totLoad -gt 0) { $counts['no_carga'] = $totLoad }
  Show-RoutineSummary -Title 'Registro DLLs/OCX' `
    -Description 'Registra DLL/OCX COM (SysWOW64). Las no-COM (Zip, OpenSSL, .NET, etc.) se omiten y no son error.' `
    -Counts $counts -FailList @($allFail) -SkipList @($allSkip)
}

function Invoke-RegistrarQrEnRojo {
  Clear-Host
  Expand-ConsoleForWork
  Write-RoutineHeader -Title 'REGISTRAR QR EN ROJO'
  Reset-StepCounters

  Write-Host '[1/3] Verificando prerequisitos...' -ForegroundColor White
  $eflex = Get-EflexWebDir
  $qrDll = $null
  if ($eflex) {
    foreach ($name in @('SB.Net.Sistemas.AFIP.dll', 'SB.NET.sistemas.afip.dll')) {
      $cand = Join-Path $eflex $name
      if (Test-Path -LiteralPath $cand) { $qrDll = $cand; break }
    }
  }
  $regAsm = Get-RegAsmPath

  if (-not $qrDll) {
    Complete-Step -Status ERROR -Message 'DLL AFIP no encontrada en EflexWeb.'
    Show-RoutineSummary -Title 'QR en Rojo'
    return
  }
  if (-not $regAsm) {
    Complete-Step -Status ERROR -Message 'RegAsm no disponible.'
    Show-RoutineSummary -Title 'QR en Rojo'
    return
  }
  Complete-Step -Status OK -Message 'Prerequisitos OK.' -Detail $qrDll

  Write-Host '[2/3] Registrando componente principal...' -ForegroundColor White
  $code = Invoke-RegAsm -DllPath $qrDll -TlbName 'SB.Net.Sistemas.AFIP.tlb' -RegAsmPath $regAsm
  if ($code -ne 0 -and $code -ne 10) {
    Complete-Step -Status ERROR -Message 'No se pudo registrar el componente AFIP.' -Detail ("exit={0}" -f $code)
  } elseif ($code -eq 10) {
    Complete-Step -Status OBS -Message 'AFIP omitido (sin tipos COM para TLB).'
  } else {
    Complete-Step -Status OK -Message 'Componente AFIP registrado.'
  }

  Write-Host '[3/3] Finalizando registro...' -ForegroundColor White
  if ($code -eq 0) {
    Complete-Step -Status OK -Message 'Registro QR finalizado.'
  } elseif ($code -eq 10) {
    Complete-Step -Status OBS -Message 'Registro QR finalizado (componente omitido).'
  } else {
    Complete-Step -Status OBS -Message 'Registro QR finalizado con errores en el componente principal.'
  }

  Write-RoutineFooter -Title 'REGISTRO DE QR EN ROJO COMPLETADO'
  Show-RoutineSummary -Title 'QR en Rojo' `
    -Description 'RegAsm /codebase de SB.Net.Sistemas.AFIP.dll (QR en Rojo).'
}

function Invoke-RegistrarCrystal {
  Clear-Host
  Expand-ConsoleForWork
  Write-RoutineHeader -Title 'REGISTRAR CRYSTAL REPORTS'
  Reset-StepCounters
  Write-ST2Log ("Crystal using regsvr32: {0}" -f (Get-RegSvr32Path))

  Write-Host 'Cerrando procesos de Crystal Reports...' -ForegroundColor DarkGray
  foreach ($proc in $script:CrystalProcesses) {
    $null = Invoke-SilentProcess -FilePath 'taskkill.exe' -ArgumentList @('/IM', $proc, '/F')
  }
  Write-Host 'Procesos cerrados. Iniciando registro...' -ForegroundColor DarkGray
  Write-Host ''

  Write-Host '[1/4] Registrando ejecutables principales...' -ForegroundColor White
  $crystalExes = @(
    (Join-Path $script:RutaSB 'Crystal6\SBRptRdoEXE6.exe')
    (Join-Path $script:RutaSB 'CrystalXI\SBRptRdoEXE.exe')
    (Join-Path $script:RutaSB 'CrystalXIMP\SBRptRdoEXEMP.exe')
  )
  $exeOk = 0
  $exeErr = 0
  $exeMissing = 0
  foreach ($exe in $crystalExes) {
    if (-not (Test-Path -LiteralPath $exe)) {
      $exeMissing++
      Write-ST2Log ("Crystal exe missing: {0}" -f $exe) 'OBS'
      continue
    }
    $prev = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
      & $exe /regserver | Out-Null
      $code = if ($null -eq $LASTEXITCODE) { 0 } else { [int]$LASTEXITCODE }
    } catch {
      $code = 1
    } finally {
      $ErrorActionPreference = $prev
    }
    if ($code -eq 0) {
      $exeOk++
      Write-ST2Log ("Crystal /regserver OK: {0}" -f (Split-Path $exe -Leaf)) 'OK'
    } else {
      $exeErr++
      Write-ST2Log ("Crystal /regserver fail: {0} code={1}" -f (Split-Path $exe -Leaf), $code) 'OBS'
    }
  }
  if ($exeErr -gt 0 -or $exeMissing -gt 0) {
    Complete-Step -Status OBS -Message 'Ejecutables Crystal con observaciones.' -Detail ("ok={0} fail={1} missing={2}" -f $exeOk, $exeErr, $exeMissing)
  } else {
    Complete-Step -Status OK -Message 'Ejecutables Crystal registrados.' -Detail ("count={0}" -f $exeOk)
  }

  $crystalDirs = @(
    @{ Label = '[2/4] Registrando librerias Crystal 6...'; Dir = (Join-Path $script:RutaSB 'Crystal6'); Name = 'Crystal 6' }
    @{ Label = '[3/4] Registrando librerias Crystal XI...'; Dir = (Join-Path $script:RutaSB 'CrystalXI'); Name = 'Crystal XI' }
    @{ Label = '[4/4] Registrando librerias Crystal XIMP...'; Dir = (Join-Path $script:RutaSB 'CrystalXIMP'); Name = 'Crystal XIMP' }
  )
  $allFail = New-Object System.Collections.Generic.List[string]
  $allSkip = New-Object System.Collections.Generic.List[string]
  $totOk = 0; $totNoCom = 0; $totErr = 0; $totSkip = 0; $totLoad = 0

  foreach ($c in $crystalDirs) {
    Write-Host $c.Label -ForegroundColor White
    if (-not (Test-Path -LiteralPath $c.Dir)) {
      Complete-Step -Status OBS -Message ("Carpeta {0} no encontrada." -f $c.Name)
      continue
    }
    $files = @(Get-ChildItem -LiteralPath $c.Dir -Filter '*.dll' -File -ErrorAction SilentlyContinue)
    if ($files.Count -eq 0) {
      Complete-Step -Status OBS -Message ("{0}: no habia DLL para registrar." -f $c.Name)
      continue
    }
    $r = Invoke-RegisterFiles -Files $files -Context $c.Name
    $totOk += $r.Ok; $totNoCom += $r.NoCom; $totErr += $r.Err; $totSkip += $r.Skip; $totLoad += $r.Load
    foreach ($x in $r.FailList) { $allFail.Add(("[{0}] {1}" -f $c.Name, $x)) }
    foreach ($x in $r.LoadList) { $allFail.Add(("[{0}] {1}" -f $c.Name, $x)) }
    foreach ($x in $r.SkipList) { $allSkip.Add(("[{0}] {1}" -f $c.Name, $x)) }
    if ($r.Err -gt 0) {
      Complete-Step -Status ERROR -Message ("{0}: con errores de registro." -f $c.Name)
    } elseif ($r.Load -gt 0) {
      Complete-Step -Status OBS -Message ("{0}: algunas librerias no cargan (dependencia faltante?)." -f $c.Name) -Detail ("no_carga={0}" -f $r.Load)
    } else {
      Complete-Step -Status OK -Message ("{0}: librerias procesadas." -f $c.Name)
    }
  }

  Write-Host 'Registrando librerias del sistema...' -ForegroundColor White
  $sysDir = Get-SysRegDir
  $sysFiles = @()
  foreach ($dll in @('MSVBVM60.DLL', 'msvbvm50.dll')) {
    $path = Join-Path $sysDir $dll
    if (Test-Path -LiteralPath $path) { $sysFiles += Get-Item -LiteralPath $path }
  }
  if ($sysFiles.Count -gt 0) {
    $r = Invoke-RegisterFiles -Files $sysFiles -Context 'Crystal-SYS'
    $totOk += $r.Ok; $totNoCom += $r.NoCom; $totErr += $r.Err; $totLoad += $r.Load
    foreach ($x in $r.FailList) { $allFail.Add($x) }
    foreach ($x in $r.LoadList) { $allFail.Add($x) }
    if ($r.Err -gt 0) {
      Complete-Step -Status ERROR -Message ('Librerias de sistema en {0} con fallos.' -f (Split-Path $sysDir -Leaf))
    } elseif ($r.Load -gt 0) {
      Complete-Step -Status OBS -Message ('Librerias de sistema en {0}: algunas no cargan.' -f (Split-Path $sysDir -Leaf))
    } else {
      Complete-Step -Status OK -Message ('Librerias de sistema en {0}.' -f (Split-Path $sysDir -Leaf))
    }
  } else {
    Complete-Step -Status OBS -Message 'No se encontraron MSVBVM en sistema.'
  }

  Write-RoutineFooter -Title 'REGISTRO DE CRYSTAL REPORTS COMPLETADO'
  $counts = @{ ok = $totOk; error = $totErr; exe_ok = $exeOk; exe_fail = $exeErr }
  if ($totNoCom -gt 0) { $counts['omitidas_no_COM'] = $totNoCom }
  if ($totSkip -gt 0) { $counts['omitidas_nombre'] = $totSkip }
  if ($totLoad -gt 0) { $counts['no_carga'] = $totLoad }
  Show-RoutineSummary -Title 'Crystal Reports' `
    -Description 'Registra ejecutables Crystal y DLLs Crystal6/XI/XIMP. Las no-COM no son error.' `
    -Counts $counts -FailList @($allFail) -SkipList @($allSkip)
}

function Invoke-RegistrarTlb {
  Clear-Host
  Expand-ConsoleForWork
  Write-RoutineHeader -Title 'REGISTRAR TLB (SJ Y FLEX)'
  Reset-StepCounters

  Write-Host '[1/5] Verificando prerequisitos...' -ForegroundColor White
  $regAsm = Get-RegAsmPath
  $eflexInfo = Get-EflexWebInfo
  $eflex = $eflexInfo.Dir
  if (-not $regAsm) {
    Complete-Step -Status ERROR -Message 'RegAsm no disponible.'
    Show-RoutineSummary -Title 'TLB'
    return
  }
  if (-not $eflex) {
    Complete-Step -Status ERROR -Message 'Carpeta EflexWeb no encontrada.' -Detail ('Se busco en: {0}\EflexWeb, Program Files, Program Files (x86) y raiz de discos.' -f $script:RutaSB)
    Show-RoutineSummary -Title 'TLB'
    return
  }
  Write-Host ('  EflexWeb: {0}  (DLL esperadas: {1}/{2})' -f $eflex, $eflexInfo.Score, $eflexInfo.Total) -ForegroundColor DarkGray
  $prereqObs = New-Object System.Collections.Generic.List[string]
  if ($script:RutaSB -and -not $eflex.StartsWith($script:RutaSB, [System.StringComparison]::OrdinalIgnoreCase)) {
    $prereqObs.Add(('EflexWeb esta fuera de la ruta del sistema ({0})' -f $script:RutaSB))
  }
  if (@($eflexInfo.Others).Count -gt 0) {
    $prereqObs.Add(('Tambien hay DLL de Eflex en: {0}' -f (@($eflexInfo.Others) -join ' ; ')))
  }
  if ($prereqObs.Count -gt 0) {
    Complete-Step -Status OBS -Message 'Prerequisitos OK (revisar carpeta EflexWeb).' -Detail (@($prereqObs) -join ' | ')
  } else {
    Complete-Step -Status OK -Message 'Prerequisitos OK.' -Detail $eflex
  }

  Write-Host '[2/5] Posicionando utilidades de registro...' -ForegroundColor White
  Complete-Step -Status OK -Message 'RegAsm listo.' -Detail $regAsm

  Write-Host '[3/5] Registrando TLB (principal)...' -ForegroundColor White
  $ok = 0
  $err = 0
  $missing = 0
  $skip = 0
  $failList = New-Object System.Collections.Generic.List[string]
  $skipList = New-Object System.Collections.Generic.List[string]
  foreach ($item in $script:TlbPrincipal) {
    $dllPath = Join-Path $eflex $item.Dll
    if (-not (Test-Path -LiteralPath $dllPath)) {
      $found = Get-ChildItem -LiteralPath $eflex -Filter $item.Dll -File -ErrorAction SilentlyContinue | Select-Object -First 1
      if (-not $found) {
        $missing++
        Write-ST2Log ("TLB missing: {0}" -f $item.Dll) 'INFO'
        continue
      }
      $dllPath = $found.FullName
    }
    $code = Invoke-RegAsm -DllPath $dllPath -TlbName $item.Tlb -RegAsmPath $regAsm
    if ($code -eq 0) {
      $ok++
    } elseif ($code -eq 10 -or ($script:LastRegAsmDetail -match '(?i)^OMITIDO')) {
      $skip++
      $skipList.Add(('{0} ({1})' -f $item.Dll, $script:LastRegAsmDetail))
    } else {
      $err++
      $why = if ($script:LastRegAsmDetail) { $script:LastRegAsmDetail } else { ('exit={0}' -f $code) }
      $failList.Add(('{0} :: {1}' -f $item.Dll, $why))
    }
  }
  if ($err -gt 0) {
    Complete-Step -Status ERROR -Message 'TLB principales con errores.' -Detail ("ok={0} fail={1} omitidas={2} missing={3}" -f $ok, $err, $skip, $missing)
  } elseif ($missing -gt 0 -and $ok -eq 0 -and $skip -eq 0) {
    Complete-Step -Status OBS -Message 'No se encontraron DLL principales para registrar.'
  } elseif ($skip -gt 0 -and $err -eq 0) {
    Complete-Step -Status OK -Message 'TLB principales OK (algunas omitidas sin COM).' -Detail ("ok={0} omitidas={1}" -f $ok, $skip)
  } else {
    Complete-Step -Status OK -Message 'TLB principales registradas.'
  }

  Write-Host '[4/5] Registrando TLB (complementarias)...' -ForegroundColor White
  $ok2 = 0
  $err2 = 0
  $missing2 = 0
  $skip2 = 0
  foreach ($item in $script:TlbComplementarias) {
    $dllPath = Join-Path $eflex $item.Dll
    if (-not (Test-Path -LiteralPath $dllPath)) {
      $found = Get-ChildItem -LiteralPath $eflex -Filter $item.Dll -File -ErrorAction SilentlyContinue | Select-Object -First 1
      if (-not $found) {
        $missing2++
        Write-ST2Log ("TLB complementaria missing: {0}" -f $item.Dll) 'INFO'
        continue
      }
      $dllPath = $found.FullName
    }
    $code = Invoke-RegAsm -DllPath $dllPath -TlbName $item.Tlb -RegAsmPath $regAsm
    if ($code -eq 0) {
      $ok2++
    } elseif ($code -eq 10 -or ($script:LastRegAsmDetail -match '(?i)^OMITIDO')) {
      $skip2++
      $skipList.Add(('{0} ({1})' -f $item.Dll, $script:LastRegAsmDetail))
    } else {
      $err2++
      $why = if ($script:LastRegAsmDetail) { $script:LastRegAsmDetail } else { ('exit={0}' -f $code) }
      $failList.Add(('{0} :: {1}' -f $item.Dll, $why))
    }
  }
  if ($err2 -gt 0) {
    Complete-Step -Status ERROR -Message 'TLB complementarias con errores.' -Detail ("ok={0} fail={1} omitidas={2} missing={3}" -f $ok2, $err2, $skip2, $missing2)
  } elseif ($missing2 -gt 0 -and $ok2 -eq 0 -and $skip2 -eq 0) {
    Complete-Step -Status OBS -Message 'No se encontraron DLL complementarias para registrar.'
  } elseif ($skip2 -gt 0 -and $err2 -eq 0) {
    Complete-Step -Status OK -Message 'TLB complementarias OK (algunas omitidas sin COM).' -Detail ("ok={0} omitidas={1}" -f $ok2, $skip2)
  } else {
    Complete-Step -Status OK -Message 'TLB complementarias registradas.'
  }

  Write-Host '[5/5] Verificando registro COM (rutas viejas)...' -ForegroundColor White
  $dllNames = @()
  foreach ($t in (@($script:TlbPrincipal) + @($script:TlbComplementarias))) { $dllNames += [string]$t.Dll }
  $stale = @(Find-ST2StaleCodeBase -DllNames $dllNames -ExpectedDir $eflex)
  if ($stale.Count -gt 0) {
    Complete-Step -Status OBS -Message 'Hay registros COM que apuntan a otra carpeta.' -Detail ('esperada={0} | ej: {1}' -f $eflex, ((@($stale) | Select-Object -First 3) -join ' ; '))
    foreach ($s in $stale) {
      $failList.Add(('Registro COM viejo: {0}' -f $s))
      Write-ST2Log ("Registro COM viejo: {0}" -f $s) 'OBS'
    }
  } else {
    Complete-Step -Status OK -Message 'Registro COM apunta a la carpeta actual.'
  }

  Write-RoutineFooter -Title 'REGISTRO DE TLBS COMPLETADO'
  $counts = @{ ok = ($ok + $ok2); fail = ($err + $err2); missing = ($missing + $missing2) }
  if (($skip + $skip2) -gt 0) { $counts['omitidas_no_COM'] = ($skip + $skip2) }
  Show-RoutineSummary -Title 'TLB' `
    -Description 'RegAsm /codebase de ensamblados EflexWeb (SJ y FLEX). Sin tipos COM se omite (no es error).' `
    -Counts $counts -FailList @($failList) -SkipList @($skipList)
}

function Invoke-RegistrarDcube {
  Clear-Host
  Expand-ConsoleForWork
  Write-RoutineHeader -Title 'REGISTRAR DCUBE'
  Reset-StepCounters

  Write-Host '[1/2] Verificando carpeta de sistema...' -ForegroundColor White
  $sysDir = Get-SysRegDir
  Complete-Step -Status OK -Message ('Usando {0}.' -f $sysDir)

  Write-Host '[2/2] Registrando componente DCUBE...' -ForegroundColor White
  $ocx = Join-Path $sysDir 'dcube.ocx'
  if (-not (Test-Path -LiteralPath $ocx)) {
    Complete-Step -Status ERROR -Message 'dcube.ocx no encontrado.' -Detail $ocx
  } else {
    $code = Invoke-RegSvr32 -TargetPath $ocx
    if ($code -ne 0) {
      Complete-Step -Status ERROR -Message 'Fallo al registrar dcube.ocx.' -Detail ("exit={0}" -f $code)
    } else {
      Complete-Step -Status OK -Message 'dcube.ocx registrado.'
    }
  }

  Write-RoutineFooter -Title 'REGISTRO DE DCUBE COMPLETADO'
  Show-RoutineSummary -Title 'DCUBE'
}
#endregion

#region Herramientas
function Invoke-CerrarBejerman {
  param(
    [ValidateSet('System', 'Session')]
    [string]$Scope = 'System'
  )
  Clear-Host
  Expand-ConsoleForWork
  $titulo = if ($Scope -eq 'System') {
    'FINALIZAR PROCESOS DEL SISTEMA'
  } else {
    'FINALIZAR PROCESOS (SESION ACTUAL)'
  }
  Write-RoutineHeader -Title $titulo
  Reset-StepCounters

  Write-Host '[1/1] Ejecutando cierre de procesos Bejerman...'
  $names = @(
    $script:BejermanProcesses |
      ForEach-Object { [System.IO.Path]::GetFileNameWithoutExtension($_) } |
      Select-Object -Unique
  )

  $targets = @()
  try {
    $targets = @(Get-Process -Name $names -ErrorAction SilentlyContinue)
  } catch {
    $targets = @()
  }

  if ($Scope -eq 'Session') {
    $sid = $null
    try { $sid = (Get-Process -Id $PID -ErrorAction Stop).SessionId } catch { }
    if ($null -ne $sid) {
      $targets = @($targets | Where-Object { $_.SessionId -eq $sid })
    }
  }

  if ($targets.Count -gt 0) {
    $listNames = @($targets | Select-Object -ExpandProperty ProcessName -Unique | Sort-Object)
    $nSessions = @($targets | Select-Object -ExpandProperty SessionId -Unique).Count
    $warn = @(
      ('Procesos: {0}' -f ($listNames -join ', '))
      ('Cantidad: {0} en {1} sesion(es)' -f $targets.Count, $nSessions)
      'Se pierden los datos no guardados en esos programas'
    )
    if ($listNames -contains 'MSACCESS') { $warn += 'Incluye Microsoft Access (puede ser ajeno a Bejerman)' }
    if (-not (Confirm-Action -Title 'Se van a finalizar procesos:' -Warnings $warn)) {
      Write-Host ''
      Write-Host 'Operacion cancelada.' -ForegroundColor Yellow
      Write-ST2Log ("Kill {0} cancelado por el usuario" -f $Scope)
      return
    }
  }

  $killed = 0
  $killedNames = @()
  if ($targets.Count -gt 0) {
    $killedNames = @($targets | Select-Object -ExpandProperty ProcessName -Unique | Sort-Object)
    # Una sola pasada: rapido (sin taskkill por cada EXE)
    $targets | Stop-Process -Force -ErrorAction SilentlyContinue
    $killed = $targets.Count
    Write-ST2Log ("Kill {0} count={1} names={2}" -f $Scope, $killed, ($killedNames -join ',')) 'OK'
  }

  if ($killed -eq 0) {
    Complete-Step -Status OBS -Message 'No habia procesos Bejerman en ejecucion.'
  } else {
    Complete-Step -Status OK -Message ('Procesos finalizados: {0}.' -f $killed) -Detail ($killedNames -join ', ')
  }

  Write-RoutineFooter -Title 'CIERRE DE PROCESOS COMPLETADO'
  Show-RoutineSummary -Title ('Kill {0}' -f $Scope) `
    -Description $(if ($Scope -eq 'System') { 'Cierra procesos Bejerman de toda la PC (con confirmacion previa).' } else { 'Cierra procesos Bejerman de la sesion actual.' }) `
    -Counts @{ finalizados = $killed }
}

function Invoke-SetDep {
  param(
    [ValidateSet('OptIn', 'AlwaysOff')]
    [string]$Mode
  )
  Clear-Host
  Expand-ConsoleForWork
  $label = if ($Mode -eq 'OptIn') { 'REACTIVAR DEP (OptIn)' } else { 'DESACTIVAR DEP (AlwaysOff)' }
  Write-RoutineHeader -Title $label
  if (-not (Confirm-Action -Title ("ATENCION: {0}" -f $label) -Warnings @(
      'Modifica la configuracion de arranque (bcdedit)'
      'Puede requerir reinicio para aplicar del todo'
    ))) {
    Write-Host ''
    Write-Host 'Operacion cancelada.' -ForegroundColor Yellow
    return
  }

  Reset-StepCounters
  $code = Invoke-SilentProcess -FilePath 'bcdedit.exe' -ArgumentList @('/set', '{current}', 'nx', $Mode)
  if ($code -ne 0) {
    Complete-Step -Status ERROR -Message 'bcdedit fallo.' -Detail ("mode={0} exit={1}" -f $Mode, $code)
  } else {
    Complete-Step -Status OK -Message ("DEP configurado: {0}." -f $Mode)
    Write-NoticeBox -Lines @(
      'Reiniciar el equipo para que el cambio de DEP'
      'tome efecto por completo.'
    )
  }
  Write-RoutineFooter -Title 'CONFIGURACION DE DEP COMPLETADA'
  Show-RoutineSummary -Title 'DEP' `
    -Description ('bcdedit /set {{current}} nx {0}. Requiere reiniciar el equipo.' -f $Mode)
}

function Invoke-QuitarCompatibilidad {
  Clear-Host
  Expand-ConsoleForWork
  Write-RoutineHeader -Title 'QUITAR COMPATIBILIDAD A EJECUTABLES'
  Reset-StepCounters

  Write-Host '[1/2] Revisando entradas AppCompat (RUNASADMIN)...' -ForegroundColor White
  $layerKey = 'HKLM:\Software\Microsoft\Windows NT\CurrentVersion\AppCompatFlags\Layers'
  $total = @($script:CompatRemoveExes).Count
  $removed = 0
  $i = 0
  foreach ($rel in $script:CompatRemoveExes) {
    $i++
    $full = Join-Path $script:RutaSB $rel
    Write-SimpleProgress -Current $i -Total $total -Label (Split-Path $rel -Leaf)
    try {
      if (Get-ItemProperty -LiteralPath $layerKey -Name $full -ErrorAction SilentlyContinue) {
        Remove-ItemProperty -LiteralPath $layerKey -Name $full -Force -ErrorAction SilentlyContinue
        $removed++
        Write-ST2Log ("Compat removed: {0}" -f $full) 'OK'
      }
    } catch { }
  }
  if ($total -gt 0) { Write-Host '' }
  Complete-Step -Status OK -Message 'Revision de entradas finalizada.' -Detail ("revisadas={0} eliminadas={1}" -f $total, $removed)

  Write-Host '[2/2] Confirmando resultado...' -ForegroundColor White
  if ($removed -eq 0) {
    Complete-Step -Status OK -Message 'No habia compatibilidad RUNASADMIN en las entradas conocidas.'
  } else {
    Complete-Step -Status OK -Message 'Compatibilidad RUNASADMIN eliminada.' -Detail ("removed={0}" -f $removed)
  }

  Write-RoutineFooter -Title 'QUITAR COMPATIBILIDAD COMPLETADO'
  Show-RoutineSummary -Title 'Quitar compatibilidad' `
    -Description 'Quita flags RUNASADMIN de ejecutables Bejerman conocidos en AppCompat Layers.' `
    -Counts @{ revisadas = $total; compat_eliminadas = $removed }
}

function Get-UpdatesPackageFolders {
  # Dentro de UPDATES: {dirDLL} {dirAPPSQL} {dirLOCALSQL} -> instalacion local
  #                    {winsys} -> C:\Windows\SysWOW64
  param([Parameter(Mandatory)][string]$UpdatesRoot)

  $specs = @(
    @{ Nombre = 'dirDLL';      Braced = '{dirDLL}';      DestKind = 'Local' }
    @{ Nombre = 'dirAPPSQL';   Braced = '{dirAPPSQL}';   DestKind = 'Local' }
    @{ Nombre = 'dirLOCALSQL'; Braced = '{dirLOCALSQL}'; DestKind = 'Local' }
    @{ Nombre = 'winsys';      Braced = '{winsys}';      DestKind = 'WinSys' }
  )

  $dirs = @()
  try {
    $dirs = @(Get-ChildItem -LiteralPath $UpdatesRoot -Directory -Force -ErrorAction SilentlyContinue)
  } catch { }

  $found = @()
  foreach ($spec in $specs) {
    $srcDir = $null
    foreach ($d in $dirs) {
      $n = [string]$d.Name
      if ($n -ieq $spec.Braced -or $n -ieq $spec.Nombre) {
        $srcDir = $d
        break
      }
    }
    if ($null -eq $srcDir) { continue }
    $found += [pscustomobject]@{
      Nombre   = [string]$spec.Nombre
      Origen   = [string]$srcDir.FullName
      DestKind = [string]$spec.DestKind
    }
  }
  return $found
}

function Resolve-UpdatesLocalTarget {
  # Un solo destino por archivo de UPDATES. NO busca copias repetidas en local.
  param(
    [Parameter(Mandatory)][string]$DestKind,
    [Parameter(Mandatory)][string]$RelativePath,
    [Parameter(Mandatory)][string]$RutaSB
  )
  $rel = $RelativePath.TrimStart('\')
  if ($DestKind -eq 'WinSys') {
    # {winsys} -> SysWOW64 (o System32 en x86)
    return (Join-Path (Get-SysRegDir) $rel)
  }
  return (Join-Path $RutaSB $rel)
}

function Invoke-CompararUpdatesFechas {
  Clear-Host
  Expand-ConsoleForWork
  Write-RoutineHeader -Title 'COMPARAR UPDATES VS LOCAL'
  Reset-StepCounters

  Write-Host '[1/3] Resolviendo UPDATES y LOCAL...' -ForegroundColor White
  $rutaUpdates = Get-RutaUpdates
  if (-not $rutaUpdates) {
    Complete-Step -Status ERROR -Message 'No se pudo leer "Ruta Instalador" del registro (UPDATES).'
    Show-RoutineSummary -Title 'Comparar UPDATES'
    return
  }
  $baseUpdates = $rutaUpdates.Trim().Trim('"').TrimEnd('\')
  if (-not (Test-Path -LiteralPath $baseUpdates)) {
    Complete-Step -Status ERROR -Message 'Ruta UPDATES invalida o inaccesible.' -Detail $baseUpdates
    Show-RoutineSummary -Title 'Comparar UPDATES'
    return
  }

  $baseLocal = $script:RutaSB
  if ([string]::IsNullOrWhiteSpace($baseLocal) -or -not (Test-Path -LiteralPath $baseLocal)) {
    Complete-Step -Status ERROR -Message 'Ruta LOCAL invalida.'
    Show-RoutineSummary -Title 'Comparar UPDATES'
    return
  }

  Write-Host ("  UPDATES: {0}" -f $baseUpdates) -ForegroundColor DarkGray
  Write-Host ("  LOCAL:   {0}" -f $baseLocal) -ForegroundColor DarkGray
  Complete-Step -Status OK -Message 'Rutas UPDATES y LOCAL resueltas.'

  Write-Host '[2/3] Comparando {dir*} y {winsys}...' -ForegroundColor White
  $packages = @()
  try {
    $packages = @(Get-UpdatesPackageFolders -UpdatesRoot $baseUpdates)
  } catch {
    Complete-Step -Status ERROR -Message 'Error al enumerar carpetas de UPDATES.' -Detail $_.Exception.Message
    Show-RoutineSummary -Title 'Comparar UPDATES'
    return
  }

  if ($packages.Count -eq 0) {
    # Diagnostico: listar lo que hay en UPDATES para campo
    $seen = @()
    try {
      $seen = @(Get-ChildItem -LiteralPath $baseUpdates -Directory -Force -ErrorAction SilentlyContinue | ForEach-Object { $_.Name })
    } catch { }
    Write-Host ('  Carpetas vistas en UPDATES: {0}' -f $(if ($seen.Count) { $seen -join ', ' } else { '(ninguna)' })) -ForegroundColor Yellow
    Complete-Step -Status OBS -Message 'No se encontraron {dirDLL}/{dirAPPSQL}/{dirLOCALSQL}/{winsys} en UPDATES.'
    Show-RoutineSummary -Title 'Comparar UPDATES' -Description 'Sin carpetas de paquete esperadas en UPDATES.'
    return
  }
  Write-Host ('  Carpetas halladas: {0}' -f (($packages | ForEach-Object { '{' + $_.Nombre + '}' }) -join ', ')) -ForegroundColor DarkGray
  Write-Host ''

  # Clave = ruta destino (1 archivo UPDATES -> 1 destino; dedupe si se repite en varios dir*)
  $byDest = @{}
  $filesScanned = 0

  foreach ($pkg in $packages) {
    Get-ChildItem -LiteralPath $pkg.Origen -Recurse -File -Force -ErrorAction SilentlyContinue | ForEach-Object {
      $filesScanned++
      $rel = $_.FullName.Substring($pkg.Origen.Length).TrimStart('\')
      $dst = Resolve-UpdatesLocalTarget -DestKind $pkg.DestKind -RelativePath $rel -RutaSB $baseLocal
      $key = $dst.ToLowerInvariant()

      $uTime = $_.LastWriteTime
      if ($byDest.ContainsKey($key)) {
        $prev = $byDest[$key]
        if ($uTime -gt $prev.FechaUpdatesRaw) {
          $prev.FechaUpdatesRaw = $uTime
          $prev.Carpeta = $pkg.Nombre
          $prev.Archivo = $rel
          $prev.OrigenUpdates = $_.FullName
        }
      } else {
        $byDest[$key] = [pscustomobject]@{
          Carpeta         = $pkg.Nombre
          Archivo         = $rel
          Destino         = $dst
          DestKind        = $pkg.DestKind
          OrigenUpdates   = $_.FullName
          FechaUpdatesRaw = $uTime
        }
      }
    }
  }

  $relevantes = New-Object System.Collections.Generic.List[object]
  $localNuevos = New-Object System.Collections.Generic.List[object]
  # Tolerancia: SMB/FAT redondean mtime (1-2 s); evita falsos positivos
  $tolSec = 2

  foreach ($key in ($byDest.Keys | Sort-Object)) {
    $row = $byDest[$key]
    $dst = $row.Destino
    $u = $row.FechaUpdatesRaw
    $labelArch = if ($row.DestKind -eq 'WinSys') {
      ('{0} => {1}' -f $row.Archivo, $dst)
    } else {
      $row.Archivo
    }

    if (-not (Test-Path -LiteralPath $dst)) {
      [void]$relevantes.Add([pscustomobject]@{
          Tipo         = 'No existe en local'
          Carpeta      = $row.Carpeta
          Archivo      = $labelArch
          FechaUpdates = $u.ToString('yyyy-MM-dd HH:mm:ss')
          FechaLocal   = '(no existe)'
          Destino      = $dst
        })
      continue
    }

    $l = (Get-Item -LiteralPath $dst).LastWriteTime
    if (($u - $l).TotalSeconds -gt $tolSec) {
      [void]$relevantes.Add([pscustomobject]@{
          Tipo         = 'Updates mas nuevo'
          Carpeta      = $row.Carpeta
          Archivo      = $labelArch
          FechaUpdates = $u.ToString('yyyy-MM-dd HH:mm:ss')
          FechaLocal   = $l.ToString('yyyy-MM-dd HH:mm:ss')
          Destino      = $dst
        })
    } elseif (($l - $u).TotalSeconds -gt $tolSec) {
      [void]$localNuevos.Add([pscustomobject]@{
          Tipo         = 'Local mas nuevo'
          Carpeta      = $row.Carpeta
          Archivo      = $labelArch
          FechaUpdates = $u.ToString('yyyy-MM-dd HH:mm:ss')
          FechaLocal   = $l.ToString('yyyy-MM-dd HH:mm:ss')
          Destino      = $dst
        })
    }
  }

  $faltantes = @($relevantes | Where-Object Tipo -eq 'No existe en local').Count
  $updNuevo = @($relevantes | Where-Object Tipo -eq 'Updates mas nuevo').Count
  $destinos = $byDest.Count
  Write-ST2Log ("Compare scanned={0} destinos={1} relevantes={2} local_nuevo={3}" -f $filesScanned, $destinos, $relevantes.Count, $localNuevos.Count)

  $failList = New-Object System.Collections.Generic.List[string]
  $skipList = New-Object System.Collections.Generic.List[string]
  Write-Host '[3/3] Resumen...'
  if ($filesScanned -eq 0) {
    Complete-Step -Status OBS -Message 'No se encontraron archivos dentro de las carpetas de paquete.'
  } elseif ($relevantes.Count -eq 0) {
    Complete-Step -Status OK -Message 'Sin diferencias relevantes (UPDATES vs LOCAL).' -Detail ("archivos_updates={0} destinos={1} local_mas_nuevo={2}" -f $filesScanned, $destinos, $localNuevos.Count)
    if ($localNuevos.Count -gt 0) {
      Write-Host ("  Nota: {0} con local mas nuevo (informativo)." -f $localNuevos.Count) -ForegroundColor DarkGray
      Write-Host ''
    }
  } else {
    Complete-Step -Status OBS -Message 'Diferencias UPDATES vs LOCAL.' -Detail ("relevantes={0} faltantes={1} updates_nuevo={2} destinos={3}" -f $relevantes.Count, $faltantes, $updNuevo, $destinos)

    Write-Host '  Muestra (primeras 15):' -ForegroundColor DarkGray
    $ordered = @($relevantes | Sort-Object Carpeta, Archivo)
    foreach ($d in @($ordered | Select-Object -First 15)) {
      Write-Host ('     - [{0}] {1}' -f $d.Carpeta, $d.Archivo) -ForegroundColor DarkYellow
      Write-Host ('         {0} | U:{1}  L:{2}' -f $d.Tipo, $d.FechaUpdates, $d.FechaLocal) -ForegroundColor DarkGray
    }
    if ($ordered.Count -gt 15) {
      Write-Host ('     ... y {0} mas (detalle en informe de sesion)' -f ($ordered.Count - 15)) -ForegroundColor DarkGray
    }
    if ($localNuevos.Count -gt 0) {
      Write-Host ("  Tambien: {0} con local mas nuevo (informativo)." -f $localNuevos.Count) -ForegroundColor DarkGray
    }
    Write-Host ''

    foreach ($d in $ordered) {
      $line = ('[{0}] {1} | {2} | U:{3} L:{4}' -f $d.Carpeta, $d.Archivo, $d.Tipo, $d.FechaUpdates, $d.FechaLocal)
      [void]$failList.Add($line)
      Write-ST2Log $line 'OBS'
    }
  }

  if ($localNuevos.Count -gt 0) {
    [void]$skipList.Add(('Total local mas nuevo: {0} (muestra)' -f $localNuevos.Count))
    foreach ($d in @($localNuevos | Sort-Object Carpeta, Archivo | Select-Object -First 10)) {
      [void]$skipList.Add(('[{0}] {1} | U:{2} L:{3}' -f $d.Carpeta, $d.Archivo, $d.FechaUpdates, $d.FechaLocal))
    }
    if ($localNuevos.Count -gt 10) {
      [void]$skipList.Add(('... y {0} mas' -f ($localNuevos.Count - 10)))
    }
  }

  Write-RoutineFooter -Title 'COMPARACION UPDATES COMPLETADA'
  Show-RoutineSummary -Title 'Comparar UPDATES' `
    -Description 'Ruta Instalador (UPDATES) vs Ruta a las DLL (LOCAL): {dirDLL}/{dirAPPSQL}/{dirLOCALSQL} y {winsys}->SysWOW64.' `
    -Counts @{
      scanned       = $filesScanned
      destinos      = $destinos
      relevantes    = $relevantes.Count
      faltantes     = $faltantes
      updates_nuevo = $updNuevo
      local_nuevo   = $localNuevos.Count
    } `
    -FailList @($failList) `
    -SkipList @($skipList)
}

function Invoke-BuscarRenombrados {
  Clear-Host
  Expand-ConsoleForWork
  Write-RoutineHeader -Title 'BUSCAR ARCHIVOS/CARPETAS RENOMBRADAS'
  Reset-StepCounters

  Write-Host '[1/2] Analizando nombres en carpeta local...' -ForegroundColor White
  $base = $script:RutaSB
  if ([string]::IsNullOrWhiteSpace($base) -or -not (Test-Path -LiteralPath $base)) {
    Complete-Step -Status ERROR -Message 'Ruta local invalida o no disponible.'
    Show-RoutineSummary -Title 'Renombrados'
    return
  }

  $base = (Resolve-Path -LiteralPath $base).Path
  Write-Host ("  Ruta: {0}" -f $base) -ForegroundColor DarkGray
  Write-Host ''

  $hits = New-Object System.Collections.Generic.List[object]
  $scanned = 0
  $errorsAccess = 0

  $items = @()
  try {
    $items = @(Get-ChildItem -LiteralPath $base -Recurse -Force -ErrorAction SilentlyContinue)
  } catch {
    $errorsAccess++
  }

  $total = $items.Count
  $i = 0
  foreach ($item in $items) {
    $i++
    $scanned++
    if (($i % 200) -eq 0 -or $i -eq $total) {
      Write-SimpleProgress -Current $i -Total $total -Label 'analizando...'
    }
    $full = $item.FullName
    if ($full -match '(?i)\\rtaccess(\\|$)') { continue }
    $n = $item.Name
    if (-not (Test-IsSuspiciousName -Name $n)) { continue }

    $tipo = if ($item.PSIsContainer) { 'CARPETA' } else { 'ARCHIVO' }
    $rel = $full.Substring($base.Length).TrimStart('\')
    $hits.Add([pscustomobject]@{
        Tipo   = $tipo
        Nombre = $n
        Ruta   = $rel
        Motivo = (Get-SuspiciousReason -Name $n)
      })
  }
  if ($total -gt 0) { Write-Host '' }

  Write-Host '[2/2] Armando resultado...' -ForegroundColor White
  $failList = New-Object System.Collections.Generic.List[string]

  if ($hits.Count -eq 0) {
    Complete-Step -Status OK -Message 'Sin nombres sospechosos.' -Detail ("analizados={0}" -f $scanned)
  } else {
    $arch = @($hits | Where-Object Tipo -eq 'ARCHIVO').Count
    $carp = @($hits | Where-Object Tipo -eq 'CARPETA').Count
    Complete-Step -Status OBS -Message 'Se detectaron nombres sospechosos.' -Detail ("total={0} arch={1} carp={2} analizados={3}" -f $hits.Count, $arch, $carp, $scanned)

    Write-Host '  Detalle:' -ForegroundColor DarkGray
    $ordered = @($hits | Sort-Object Tipo, Ruta)
    $showMax = 40
    $show = @($ordered | Select-Object -First $showMax)
    foreach ($h in $show) {
      Write-Host ('     - [{0}] {1}' -f $h.Tipo, $h.Ruta) -ForegroundColor DarkYellow
      Write-Host ('         motivo: {0}' -f $h.Motivo) -ForegroundColor DarkGray
    }
    if ($ordered.Count -gt $showMax) {
      Write-Host ('     ... y {0} mas (detalle en informe de sesion)' -f ($ordered.Count - $showMax)) -ForegroundColor DarkGray
    }
    Write-Host ''

    foreach ($h in $ordered) {
      $line = ('[{0}] {1} ({2})' -f $h.Tipo, $h.Ruta, $h.Motivo)
      $failList.Add($line)
      Write-ST2Log $line 'OBS'
    }
  }

  Write-RoutineFooter -Title 'BUSQUEDA DE RENOMBRADOS COMPLETADA'
  Show-RoutineSummary -Title 'Renombrados' `
    -Description 'Busca archivos/carpetas con nombres sospechosos (old, bak, copia, backup, temp, __, etc.) en la instalacion local.' `
    -Counts @{ analizados = $scanned; coincidencias = $hits.Count } `
    -FailList @($failList)
}

function Get-FileDetailVersions {
  param([Parameter(Mandatory)][string]$Path)
  $fileVer = '-'
  $prodVer = '-'
  try {
    $vi = [System.Diagnostics.FileVersionInfo]::GetVersionInfo($Path)
    $fv = ([string]$vi.FileVersion).Trim()
    $pv = ([string]$vi.ProductVersion).Trim()
    if (-not [string]::IsNullOrWhiteSpace($fv)) { $fileVer = $fv }
    if (-not [string]::IsNullOrWhiteSpace($pv)) { $prodVer = $pv }
  } catch { }
  return [pscustomobject]@{ FileVersion = $fileVer; ProductVersion = $prodVer }
}

function Invoke-ExportarInventarioLocal {
  Clear-Host
  Expand-ConsoleForWork
  Write-RoutineHeader -Title 'INVENTARIO FECHAS Y VERSIONES (LOCAL)'
  Reset-StepCounters

  $base = $script:RutaSB
  if ([string]::IsNullOrWhiteSpace($base) -or -not (Test-Path -LiteralPath $base)) {
    Complete-Step -Status ERROR -Message 'Ruta local invalida o no disponible.'
    Show-RoutineSummary -Title 'Inventario LOCAL'
    return
  }
  $base = (Resolve-Path -LiteralPath $base).Path

  Write-Host '[1/2] Leyendo archivos de la carpeta raiz (sin subcarpetas)...' -ForegroundColor White
  Write-Host ("  Ruta: {0}" -f $base) -ForegroundColor DarkGray
  Write-Host ''

  $files = @()
  try {
    $files = @(Get-ChildItem -LiteralPath $base -File -Force -ErrorAction SilentlyContinue)
  } catch { }

  $total = $files.Count
  if ($total -eq 0) {
    Complete-Step -Status OBS -Message 'No se encontraron archivos en la carpeta raiz.'
    Show-RoutineSummary -Title 'Inventario LOCAL'
    return
  }

  $rows = New-Object System.Collections.Generic.List[object]
  $i = 0
  $withVer = 0
  foreach ($f in $files) {
    $i++
    if (($i % 50) -eq 0 -or $i -eq $total) {
      Write-SimpleProgress -Current $i -Total $total -Label $f.Name
    }
    $vers = Get-FileDetailVersions -Path $f.FullName
    if ($vers.FileVersion -ne '-' -or $vers.ProductVersion -ne '-') { $withVer++ }
    $rows.Add([pscustomobject]@{
        Nombre         = $f.Name
        Fecha          = $f.LastWriteTime
        FileVersion    = $vers.FileVersion
        ProductVersion = $vers.ProductVersion
      })
  }
  if ($total -gt 0) { Write-Host '' }
  Complete-Step -Status OK -Message 'Lectura de carpeta raiz completada.' -Detail ("archivos={0}" -f $total)

  Write-Host '[2/2] Armando TXT...' -ForegroundColor White

  $ordered = @($rows | Sort-Object Nombre)
  $nameW = 28
  foreach ($r in $ordered) {
    if ($r.Nombre.Length -gt $nameW) { $nameW = $r.Nombre.Length }
  }
  $nameW = [Math]::Min($nameW, 60)

  $rule = ('=' * 110)
  $thin = ('-' * 110)
  $sb = New-Object System.Text.StringBuilder
  [void]$sb.AppendLine($rule)
  [void]$sb.AppendLine('  INVENTARIO LOCAL  |  carpeta raiz (sin subcarpetas)')
  [void]$sb.AppendLine($rule)
  [void]$sb.AppendLine(('  Equipo : {0}' -f $env:COMPUTERNAME))
  [void]$sb.AppendLine(('  Usuario: {0}' -f $env:USERNAME))
  [void]$sb.AppendLine(('  Fecha  : {0:dd/MM/yyyy HH:mm:ss}' -f (Get-Date)))
  [void]$sb.AppendLine(('  Ruta   : {0}' -f $base))
  [void]$sb.AppendLine(('  Total  : {0} archivos  |  {1} con version' -f $total, $withVer))
  [void]$sb.AppendLine($rule)
  [void]$sb.AppendLine('')
  [void]$sb.AppendLine(('  {0}  {1,-19}  {2,-22}  {3}' -f 'ARCHIVO'.PadRight($nameW), 'FECHA MODIFICACION', 'VERSION ARCHIVO', 'VERSION PRODUCTO'))
  [void]$sb.AppendLine(('  {0}  {1,-19}  {2,-22}  {3}' -f (('-' * $nameW)), ('-' * 19), ('-' * 22), ('-' * 22)))
  foreach ($r in $ordered) {
    [void]$sb.AppendLine(('  {0}  {1:yyyy-MM-dd HH:mm:ss}  {2,-22}  {3}' -f $r.Nombre.PadRight($nameW), $r.Fecha, $r.FileVersion, $r.ProductVersion))
  }
  [void]$sb.AppendLine('')
  [void]$sb.AppendLine($rule)
  [void]$sb.AppendLine('  Fin del inventario (solo raiz).')
  [void]$sb.AppendLine($rule)

  $stamp = Get-Date -Format 'yyyyMMdd_HHmmss'
  $name = ('ST2_INVENTARIO_LOCAL_{0}.txt' -f $stamp)
  $saved = $null
  $candidates = New-Object System.Collections.Generic.List[string]
  try {
    $desk = [Environment]::GetFolderPath('Desktop')
    if ($desk) { $candidates.Add((Join-Path $desk $name)) }
  } catch { }
  if ($script:LogDir) { $candidates.Add((Join-Path $script:LogDir $name)) }

  $utf8 = New-Object System.Text.UTF8Encoding $true
  $text = $sb.ToString()
  foreach ($p in $candidates) {
    try {
      $dir = Split-Path -Parent $p
      if ($dir -and -not (Test-Path -LiteralPath $dir)) {
        $null = New-Item -ItemType Directory -Path $dir -Force
      }
      [System.IO.File]::WriteAllText($p, $text, $utf8)
      $saved = $p
      break
    } catch { }
  }

  if (-not $saved) {
    Complete-Step -Status ERROR -Message 'No se pudo guardar el TXT.'
    Show-RoutineSummary -Title 'Inventario LOCAL'
    return
  }

  Complete-Step -Status OK -Message 'Inventario generado.' -Detail $saved
  Write-Host ("  Archivo: {0}" -f $saved) -ForegroundColor Cyan
  Write-Host '  Se abre con el Bloc de notas.' -ForegroundColor DarkGray
  try { Start-Process -FilePath 'notepad.exe' -ArgumentList $saved | Out-Null } catch { }

  Write-RoutineFooter -Title 'INVENTARIO LOCAL COMPLETADO'
  Show-RoutineSummary -Title 'Inventario LOCAL' `
    -Description ('Exporta nombre, fecha, version de archivo y version producto de la carpeta raiz local. TXT: {0}' -f $saved) `
    -Counts @{ archivos = $total; con_version = $withVer }
}

function Get-TargetUserRegistryRoot {
  # Con elevacion, HKCU es el admin: apuntar al usuario de la sesion activa
  $candidates = New-Object System.Collections.Generic.List[string]

  try {
    $explorers = $null
    try { $explorers = Get-CimInstance Win32_Process -Filter "Name='explorer.exe'" -ErrorAction Stop } catch { }
    if (-not $explorers) {
      try { $explorers = Get-WmiObject Win32_Process -Filter "Name='explorer.exe'" -ErrorAction Stop } catch { }
    }
    foreach ($p in @($explorers)) {
      $user = $null
      $domain = $null
      try {
        $owner = Invoke-CimMethod -InputObject $p -MethodName GetOwner -ErrorAction Stop
        if ($owner) { $user = $owner.User; $domain = $owner.Domain }
      } catch {
        try {
          $owner = $p.GetOwner()
          if ($owner -and $owner.ReturnValue -eq 0) {
            $user = $owner.User
            $domain = $owner.Domain
          } elseif ($owner -and $owner.User) {
            $user = $owner.User
            $domain = $owner.Domain
          }
        } catch { }
      }
      if ($user) {
        $account = if ($domain) { '{0}\{1}' -f $domain, $user } else { $user }
        $candidates.Add($account)
      }
    }
  } catch { }

  try {
    $cs = $null
    try { $cs = Get-CimInstance Win32_ComputerSystem -ErrorAction Stop } catch { }
    if (-not $cs) {
      try { $cs = Get-WmiObject Win32_ComputerSystem -ErrorAction Stop } catch { }
    }
    if ($cs -and $cs.UserName) { $candidates.Add([string]$cs.UserName) }
  } catch { }

  $candidates.Add(('{0}\{1}' -f $env:USERDOMAIN, $env:USERNAME))

  foreach ($account in ($candidates | Select-Object -Unique)) {
    try {
      $sid = ([System.Security.Principal.NTAccount]$account).Translate([System.Security.Principal.SecurityIdentifier]).Value
      $root = "Registry::HKEY_USERS\$sid"
      if (Test-Path -LiteralPath $root) {
        return [pscustomobject]@{ Root = $root; Account = $account; Sid = $sid }
      }
    } catch { }
  }

  return [pscustomobject]@{ Root = 'HKCU:'; Account = ('{0}\{1}' -f $env:USERDOMAIN, $env:USERNAME); Sid = 'HKCU' }
}

function Invoke-MostrarUnidadesRed {
  Clear-Host
  Expand-ConsoleForWork
  Write-RoutineHeader -Title 'MOSTRAR UNIDADES DE RED'
  Write-Host 'Se va a configurar en el registro (HKLM):' -ForegroundColor DarkGray
  Write-Host '  SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' -ForegroundColor DarkGray
  Write-Host '  EnableLinkedConnections = 1 (DWORD)' -ForegroundColor DarkGray
  Write-Host ''
  Write-Host 'Esto permite ver las unidades de red mapeadas tambien' -ForegroundColor DarkGray
  Write-Host 'cuando un proceso corre como administrador (UAC).' -ForegroundColor DarkGray
  Write-Host ''

  if (-not (Ask-YesNo 'Aplicar este cambio?')) {
    Write-Host 'Operacion cancelada.' -ForegroundColor Yellow
    return
  }

  Reset-StepCounters
  Write-Host '[1/1] Aplicando EnableLinkedConnections...' -ForegroundColor White
  $key = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'
  try {
    if (-not (Test-Path -LiteralPath $key)) {
      $null = New-Item -Path $key -Force
    }

    $current = $null
    try {
      $current = (Get-ItemProperty -LiteralPath $key -Name 'EnableLinkedConnections' -ErrorAction Stop).EnableLinkedConnections
    } catch { }

    if ($current -eq 1) {
      Complete-Step -Status OK -Message 'EnableLinkedConnections ya estaba en 1.' -Detail 'sin cambios'
    } else {
      Set-ItemProperty -LiteralPath $key -Name 'EnableLinkedConnections' -Value 1 -Type DWord -Force
      $check = (Get-ItemProperty -LiteralPath $key -Name 'EnableLinkedConnections' -ErrorAction Stop).EnableLinkedConnections
      if ($check -eq 1) {
        Complete-Step -Status OK -Message 'EnableLinkedConnections configurado en 1.' -Detail ("antes={0}" -f $(if ($null -eq $current) { 'ausente' } else { $current }))
      } else {
        Complete-Step -Status ERROR -Message 'No se pudo verificar el valor escrito.'
      }
    }
  } catch {
    Complete-Step -Status ERROR -Message 'No se pudo escribir en el registro.' -Detail $_.Exception.Message
  }

  Write-NoticeBox -Lines @(
    'Luego de ejecutar el proceso, hay que'
    'reiniciar el equipo para que tome el cambio.'
  )

  Write-RoutineFooter -Title 'MOSTRAR UNIDADES DE RED COMPLETADO'
  Show-RoutineSummary -Title 'Mostrar Unidades de RED en Bejerman' `
    -Description 'Setea EnableLinkedConnections=1 en Policies\System (HKLM). Requiere reiniciar el equipo.'
}

function Invoke-FixLentitudTalonariosRdp {
  Clear-Host
  Expand-ConsoleForWork
  Write-RoutineHeader -Title 'LENTITUD TALONARIOS DE RDP'
  $target = Get-TargetUserRegistryRoot
  Write-Host ("Usuario objetivo: {0}" -f $target.Account) -ForegroundColor Cyan
  Write-Host 'Se va a configurar:' -ForegroundColor DarkGray
  Write-Host '  Software\Sistemas Bejerman' -ForegroundColor DarkGray
  Write-Host '  Leer Impresoras = 1' -ForegroundColor DarkGray
  Write-Host ''

  if (-not (Ask-YesNo 'Aplicar este cambio?')) {
    Write-Host 'Operacion cancelada.' -ForegroundColor Yellow
    return
  }

  Reset-StepCounters
  Write-Host '[1/1] Aplicando valor en registro...' -ForegroundColor White
  $key = Join-Path $target.Root 'Software\Sistemas Bejerman'
  try {
    if (-not (Test-Path -LiteralPath $key)) {
      $null = New-Item -Path $key -Force
    }
    Set-ItemProperty -LiteralPath $key -Name 'Leer Impresoras' -Value '1' -Type String -Force
    $check = (Get-ItemProperty -LiteralPath $key -Name 'Leer Impresoras' -ErrorAction Stop).'Leer Impresoras'
    if ($check -eq '1') {
      Complete-Step -Status OK -Message 'Valor Leer Impresoras configurado.' -Detail ("user={0}" -f $target.Account)
    } else {
      Complete-Step -Status ERROR -Message 'No se pudo verificar el valor escrito.'
    }
  } catch {
    Complete-Step -Status ERROR -Message 'No se pudo escribir en el registro.' -Detail $_.Exception.Message
  }

  Write-RoutineFooter -Title 'LENTITUD TALONARIOS RDP COMPLETADO'
  Show-RoutineSummary -Title 'Lentitud Talonarios RDP' `
    -Description ('Setea Leer Impresoras=1 para {0}.' -f $target.Account)
}

function Invoke-FixLentitudImpresionTerminalServer {
  Clear-Host
  Expand-ConsoleForWork
  Write-RoutineHeader -Title 'LENTITUD AL EMITIR/IMPRIMIR EN RDP'
  $target = Get-TargetUserRegistryRoot
  Write-Host ("Usuario objetivo: {0}" -f $target.Account) -ForegroundColor Cyan
  Write-Host 'Se van a eliminar las impresoras mapeadas en:' -ForegroundColor DarkGray
  Write-Host '  Software\Microsoft\Windows NT\CurrentVersion\Devices' -ForegroundColor DarkGray
  Write-Host ''

  if (-not (Ask-YesNo 'Eliminar esas entradas de impresoras?')) {
    Write-Host 'Operacion cancelada.' -ForegroundColor Yellow
    return
  }

  Reset-StepCounters
  Write-Host '[1/1] Limpiando Devices...' -ForegroundColor White
  $key = Join-Path $target.Root 'Software\Microsoft\Windows NT\CurrentVersion\Devices'
  $removed = 0
  $failList = New-Object System.Collections.Generic.List[string]

  if (-not (Test-Path -LiteralPath $key)) {
    Complete-Step -Status OBS -Message 'La clave Devices no existe (nada para limpiar).'
    Write-RoutineFooter -Title 'LENTITUD EMITIR/IMPRIMIR RDP COMPLETADO'
    Show-RoutineSummary -Title 'Lentitud al Emitir/Imprimir en RDP' `
      -Description ('Limpia Devices para {0}.' -f $target.Account)
    return
  }

  $bk = @(Backup-ST2RegKeys -Tag 'devices' -Keys @((ConvertTo-RegExePath -PsPath $key)))
  if ($bk.Count -gt 0) {
    Write-Host ('  Respaldo: {0}' -f $bk[0]) -ForegroundColor DarkGray
  } else {
    Write-Host '  [OBS] No se pudo crear el respaldo .reg de Devices.' -ForegroundColor Yellow
  }

  try {
    $props = Get-ItemProperty -LiteralPath $key -ErrorAction Stop
    $names = @($props.PSObject.Properties |
        Where-Object { $_.MemberType -eq 'NoteProperty' -and $_.Name -notmatch '^PS' } |
        Select-Object -ExpandProperty Name)

    foreach ($name in $names) {
      try {
        Remove-ItemProperty -LiteralPath $key -Name $name -Force -ErrorAction Stop
        $removed++
        Write-ST2Log ("Devices removed [{0}]: {1}" -f $target.Account, $name) 'OK'
      } catch {
        $failList.Add($name)
        Write-ST2Log ("Devices remove fail: {0} :: {1}" -f $name, $_.Exception.Message) 'ERROR'
      }
    }

    if ($failList.Count -gt 0) {
      Complete-Step -Status OBS -Message 'Limpieza parcial de impresoras.' -Detail ("eliminadas={0} fallos={1}" -f $removed, $failList.Count)
    } elseif ($removed -eq 0) {
      Complete-Step -Status OK -Message 'No habia impresoras listadas en Devices.'
    } else {
      Complete-Step -Status OK -Message 'Impresoras eliminadas de Devices.' -Detail ("eliminadas={0} user={1}" -f $removed, $target.Account)
    }
  } catch {
    Complete-Step -Status ERROR -Message 'No se pudo leer/limpiar Devices.' -Detail $_.Exception.Message
  }

  Write-NoticeBox -Lines @(
    'Luego de ejecutar el proceso, hay que cerrar'
    'la sesion de Windows y volver a iniciarla.'
  )

  Write-RoutineFooter -Title 'LENTITUD EMITIR/IMPRIMIR RDP COMPLETADO'
  Show-RoutineSummary -Title 'Lentitud al Emitir/Imprimir en RDP' `
    -Description ('Elimina Devices para {0}. Luego cerrar sesion de Windows y volver a iniciarla.' -f $target.Account) `
    -Counts @{ eliminadas = $removed } `
    -FailList @($failList)
}
#endregion

#region Main
function Start-ST2 {
  Test-ST2PowerShellVersion

  # Etapa de arranque (ventana oculta): si algo falla aca, avisar en vez de quedar invisible.
  # Solo cubre acceso/elevacion/consola; las rutinas de los menus quedan FUERA (sus errores no abortan la sesion).
  try {
    if (Test-ST2RelaunchLoop) {
      throw ('Se detecto un bucle de relanzamientos (el proceso no obtiene permisos de administrador o no puede iniciar). Cierre esta ventana y ejecute ST2-PS.bat con "Ejecutar como administrador" o consulte a soporte. ' + (Get-ST2StartupInfo))
    }
    Restart-ST2InConhost
    if (-not (Test-ST2Win32Helper)) {
      throw 'No se pudo inicializar el manejo de ventana (modo restringido de PowerShell o antivirus). Ejecute ST2 desde una consola visible o consulte a soporte.'
    }
    Request-ST2Access
    Request-Elevation
    Initialize-Console
  } catch {
    Show-ST2Fatal -Message ('Error al iniciar: ' + $_.Exception.Message)
    exit 1
  }

  Initialize-ST2Log
  Write-ST2Environment

  $script:RutaSB = Get-RutaSB
  if (-not $script:RutaSB) {
    Write-Host ''
    Write-Host 'No se pudo obtener la ruta de instalacion.'
    Write-Host 'Se busco en:'
    Write-Host '  HKLM\SOFTWARE\WOW6432Node\Sistemas Bejerman'
    Write-Host '  HKLM\SOFTWARE\Sistemas Bejerman'
    Write-Host '  y rutas tipicas de Program Files.'
    Write-Host 'Revise la propiedad "Ruta a las DLL" (u equivalente).'
    Write-Host ''
    Write-ST2Log 'RutaSB no resuelta' 'ERROR'
    Read-Host 'Presione ENTER para salir'
    exit 1
  }

  Write-ST2Log ("RutaSB={0}" -f $script:RutaSB)
  Show-Home
  Show-MainMenu
}

Start-ST2
#endregion
