# ST2 BAT

Consola de campo en **PowerShell** para mantenimiento Bejerman: planilla técnica, registro de componentes y diagnóstico de la instalación.

Se abre como `.bat` en el puesto, sin instalar nada extra.

> Fuente de verdad: `ST2.ps1`. Entregable de campo: `ST2-PS.bat` (el mismo script, con cabecera para doble clic).

Las herramientas ST2 no representan productos ni posiciones oficiales de Thomson Reuters.

## Qué incluye

| Menú | Descripción |
|------|-------------|
| **Planilla técnica** | Permisos de carpeta y registro, UAC, compatibilidad, región AR y ODBC |
| **Registración** | DLLs, Crystal Reports, QR en rojo, TLB (SJ/FLEX) y DCUBE |
| **Herramientas TEC** | Cerrar procesos, DEP, fechas de UPDATES, archivos renombrados, compatibilidad y lentitud en RDP |
| **Informe de sesión** | Resumen de pasos OK / observación / error y TXT en disco |

## Requisitos

- Windows 10/11
- Windows PowerShell 5.1 (viene con Windows)
- Ejecutar como administrador (el script pide elevación si hace falta)

## Ejecutar

Doble clic en `ST2-PS.bat`, o desde consola:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\ST2.ps1
```

## Estructura

```
ST2-BAT/
├── ST2.ps1       ← fuente (editar acá)
└── ST2-PS.bat    ← entregable de campo (mismo script + launcher)
```

Si cambiás `ST2.ps1`, copiá el cuerpo al `.bat` (dejá la cabecera `@echo off` / `Invoke-Expression`) antes de llevarlo a un puesto.

## Suite ST2

- [ST2 WEB](https://github.com/SoyTolei/ST2-WEB) — portal del agente
- [ST2 Herramientas SQL](https://github.com/SoyTolei/ST2-Herramientas-SQL) — backup, restore y profiler
- [ST2 Chile](https://github.com/SoyTolei/ST2-Chile) — backups LpContab / LpRemu
