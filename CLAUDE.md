# ST2 — Soluciones Tecnológicas Bejerman

Herramienta operativa TEC para soporte en campo sobre **Bejerman SQL**.
Consola PowerShell embebida en un `.bat` único que llevan los técnicos a cliente.

## Comunicación

- Responder siempre en **español**.
- Ser directo y conciso; no relleno.
- No crear archivos extra (README, launchers, etc.) salvo que se pida.
- Entregable de campo: **solo `ST2-PS.bat`**. No regenerar ni proponer `ST2-Launch.vbs` ni otros launchers.

## Archivos

| Archivo | Rol |
|---------|-----|
| `ST2.ps1` | **Fuente de verdad.** Editar acá. |
| `ST2-PS.bat` | Entregable polyglot (header CMD + script embebido). Regenerar después de cada cambio. |
| `rebuild-st2.ps1` | Regenera `ST2-PS.bat` desde `ST2.ps1`. |
| `CLAUDE.md` | Este contexto para Claude. |
| `README.md`, `.gitignore`, `.gitattributes` | Para publicar en GitHub (pedidos por el usuario). `.gitattributes` fuerza CRLF en `.bat`/`.ps1`. |

No hay git remoto obligatorio. Carpeta de trabajo local. El usuario **publica desde otra PC**: desde acá no ejecutar `git`, no publicar ni lanzar nada elevado (probar elevación/UAC solo en sus VM VMware o en clientes).

## Cómo regenerar el BAT

Después de tocar `ST2.ps1`:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File ".\rebuild-st2.ps1"
```

O abrir `rebuild-st2.ps1` y ejecutarlo. Subir `$script:ST2Version` en `ST2.ps1` cuando el cambio sea publicable.

## Requisitos técnicos

- Windows 7 SP1 / Server 2008 R2 en adelante.
- PowerShell **3.0+** (en Win7: WMF 5.1).
- Corre elevado (pide admin tras la clave).
- Rutas Bejerman desde regedit:
  - `HKLM\SOFTWARE\WOW6432Node\Sistemas Bejerman` (o sin WOW6432Node)
  - Propiedades típicas: **Ruta a las DLL** (LOCAL), **Ruta Instalador** (UPDATES).

## Flujo de arranque

1. Doble clic `ST2-PS.bat` → lanza PowerShell `-WindowStyle Hidden`.
2. Pantalla de acceso (clave) se dibuja **oculta** y recién ahí se muestra centrada.
3. Clave correcta → elevación UAC (si hace falta) → consola principal centrada → home → menús.
4. Flag `ST2_AUTH_OK=1` evita pedir clave de nuevo tras elevación.

### Acceso / clave

- Función: `Request-ST2Access` / `Test-ST2Password`.
- La clave real no se documenta acá; el script solo guarda su SHA256 (candado cosmético: el script es legible).
- Hash esperado: `a391382e4e470001b1afd868105cd91086ea35e8e3968119e4f2458bc51466fc`
- UI acceso: título `Suite ST2 - Soluciones Tecnologicas para Bejerman SQL`, prompt `Clave:`.
- Consola de acceso: ~58×10, centrada en área útil (un poco arriba del centro óptico).
- Evitar flash: no mostrar la ventana hasta tener el UI dibujado; no inventar tamaño en píxeles (usar `GetWindowRect` + `MoveWindow` solo para posición).

## Menús actuales

### Principal
1. Verificar planilla tecnica  
2. Registracion y Desregistracion  
3. Herramientas TEC  
4. Ver resumen / informe de sesion  
5. Salir  

### Registración y Desregistración
1 / 1.5 Finalizar procesos (sistema / sesión)  
2 Registrar DLLs  
3 Registrar Crystal Reports  
4 Registrar QR en Rojo  
5 Registrar TLB (SJ y FLEX)  
6 Registrar DCUBE  
7 Menu Principal  

### Herramientas TEC
1. Desactivar DEP  
2. Comparar fechas entre UPDATES & Local  
3. Buscar archivos renombrados  
4. Quitar compatibilidad a ejecutables  
5. Mostrar Unidades de RED en Bejerman (`EnableLinkedConnections=1`, luego reiniciar)  
6. Lentitud Talonarios de RDP  
7. Lentitud al Emitir/Imprimir en RDP  
8. Inventario fechas y versiones (LOCAL) — solo raíz, no subcarpetas  
9. Reactivar DEP (OptIn)  
10. Menu Principal  

## Lógica importante (campo)

### Seguridad operativa (agregado 2026.11.25a)
- `Get-RutaSB` rechaza raíz de unidad / carpetas del sistema (`Test-ST2SafeInstallPath`); el home muestra el origen de la ruta (registro vs ruta típica).
- Planilla e ítem 7 de RDP exportan `.reg` de respaldo a `%TEMP%\ST2\ST2_respaldo_*.reg` antes de tocar el registro (`Backup-ST2RegKeys`).
- Planilla: icacls por SID `*S-1-1-0` (una pasada, `/C`); regionales van al usuario de la sesión (`Get-TargetUserRegistryRoot`), no al admin elevado; avisa reinicio por UAC.
- Finalizar procesos pide confirmación (lista procesos; avisa si incluye MSACCESS).
- Elevación: copia el script a `%TEMP%\ST2` (evita unidades mapeadas/UNC) y muestra la ventana si falla la carga. `New-ST2EncodedBoot` pone en try/catch **solo la carga** del script, nunca la ejecución: un try/catch alrededor de la ejecución abortaría la sesión ante cualquier error de una rutina (hoy se muestran y se sigue). No envolver `Show-MainMenu`/rutinas en try/catch global.
- Arranque (`Start-ST2`): solo la etapa acceso/elevación/consola va en try/catch; si falla (o el helper Win32 no compila por modo restringido/antivirus) se muestra la ventana o un MessageBox (`Show-ST2Fatal`) en vez de quedar oculto.
- Windows Terminal: si existe `WT_SESSION` se relanza (una vez, `ST2_CONHOST=1`) y se eleva dentro de `conhost.exe`, porque WT rompe ocultar/mover/centrar. Sin `WT_SESSION` (Win7/2012/2016/2019/Win10 con consola clásica) no cambia nada. El relanzamiento nunca pasa `ST2_AUTH_OK`.
- Elevación: el proceso elevado recibe `ST2_ELEV=1`; si aun así no es admin, `Request-Elevation` lanza error (con `Get-ST2StartupInfo`: usuario/admin/profundidad/WT/versión) en vez de relanzar otra vez.
- Corte de bucles: cada relanzamiento (conhost / elevación) incrementa `ST2_DEPTH`; si llega a 3 (`Test-ST2RelaunchLoop`) se muestra el error y se sale. Camino normal: BAT 0 → conhost 1 → elevado 2. Sin esto, un proceso elevado que no queda como admin se relanzaba sin parar (ventanas parpadeando; los procesos elevados no se pueden terminar desde un Administrador de tareas sin elevar).
- `Write-ST2Environment`: una línea `ENV ...` (SO, build, PS, CLR, bitness, host) en el **log** de sesión. No va al informe ni crea archivos.
- regsvr32: 4 = no COM (omitido), 3 = no carga (OBS, dependencia faltante/bitness), resto = ERROR.
- Comparar UPDATES: tolerancia de 2 s en fechas; `{winsys}` → SysWOW64 o System32 en x86 (`Get-SysRegDir`).
- `rebuild-st2.ps1` valida sintaxis (AST) antes de generar el BAT, fuerza CRLF y verifica que el BAT coincida con la fuente.
- Avisos de reinicio / cerrar sesión: `Write-NoticeBox` (planilla, unidades de red, DEP, RDP Devices). Encabezado/pie de rutina: `Write-RoutineHeader` / `Write-RoutineFooter` (también en Finalizar procesos y DEP).

### Comparar UPDATES vs LOCAL
- UPDATES = `Ruta Instalador` → carpetas `{dirDLL}`, `{dirAPPSQL}`, `{dirLOCALSQL}`, `{winsys}`.
- LOCAL = `Ruta a las DLL`.
- `{winsys}` se compara contra `SysWOW64` (o System32 en x86).
- Reportar: faltantes en local, o UPDATES más nuevo que local.
- Local más nuevo = informativo, no error.

### Renombrados
- Tokens: old, bak, copia, backup, __, etc.
- `nuevo`/`nueva` solo con `_` o `-` (estricto).
- Ignorar falso positivo tipo Banco de Córdoba / “formato nuevo de bancón”.

### RegAsm / TLB
- Warnings `RA0000` de `/codebase` sin firma → **omitir**, no marcar ERROR.
- Ensamblados sin tipos COM → OMITIDO.
- Carpeta EflexWeb (`Get-EflexWebInfo`): no asume `Program Files (x86)`. Busca en pista de registro, `<Ruta a las DLL>` y su padre, Program Files, x86 y raíz de discos fijos; elige la que tenga más DLL esperadas (empate → la de la ruta del sistema) y avisa si hay otra con DLL.
- TLB paso 5/5: `Find-ST2StaleCodeBase` revisa `InprocServer32\CodeBase` (vistas 32/64) y avisa (OBS) si las DLL quedaron registradas en otra carpeta. Solo reporta, no borra.

### Informe de sesión
- `%TEMP%\ST2\ST2_informe_sesion.txt` (+ log con timestamp).
- Se actualiza al terminar cada rutina.

### Estética UI
- Consola negra; cyan en líneas; amarillo acotado (no “Boca Juniors” en todo).
- Menús: bloque centrado entero (`Write-MenuBox`), no opciones “volando”.
- Sin textos tipo “Escriba el numero y pulse ENTER”.
- Tras resize de ventana (Fit/Expand/Initialize), **recentrar** con `Move-ST2ConsoleToCenter`.

## Convenciones de código

- PowerShell 3+ compatible (evitar APIs solo de PS5 cuando se pueda; hay fallbacks WMI/CIM).
- `Set-StrictMode -Version Latest`; inicializar variables de script usadas (`$script:ST2Self`, etc.).
- Preferir `%WINDIR%` / `Get-ST2WinDir` antes que hardcode `C:\Windows`.
- Textos de consola: preferir ASCII en pantallas críticas (evitar `ñ` si rompe codepage); en menús ya se usa sin tildes en varios lados.
- Al agregar menú: renumerar opciones y el `switch` juntos.
- No commitear secretos; la clave ya va hasheada.

## Version actual

`$script:ST2Version = '2026.12.16a'`

## Qué NO hacer

- No volver a CMD puro.
- No crear múltiples BAT (`ST2.bat`, launchers, etc.) — solo mantener `ST2-PS.bat`.
- No ampliar el alcance con docs no pedidos.
- No romper compatibilidad Win7/2012 sin avisar.
