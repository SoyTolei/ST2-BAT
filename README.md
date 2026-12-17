# ST2 - Soluciones Tecnologicas Bejerman

Herramienta operativa para soporte en campo sobre **Bejerman SQL**. Es una consola PowerShell embebida en un unico `.bat` que se lleva al cliente.

## Uso

1. Copiar `ST2-PS.bat` al equipo del cliente (no hace falta instalar nada).
2. Doble clic. Ingresar la clave de acceso y aceptar el aviso de UAC.
3. Elegir la opcion en los menus.

> `ST2-PS.bat` es el unico archivo que se entrega. El resto del repo es para mantenerlo.

## Requisitos

- Windows 7 SP1 / Server 2008 R2 o superior (en Windows 7: WMF 5.1 para tener PowerShell 5.1; minimo PowerShell 3.0).
- Usuario con permisos de administrador (la herramienta se eleva sola tras la clave).
- Bejerman SQL instalado: las rutas se leen del registro (`HKLM\SOFTWARE\WOW6432Node\Sistemas Bejerman`, o sin `WOW6432Node`).

## Menus

**Principal:** verificar planilla tecnica, registracion y desregistracion, herramientas TEC, informe de sesion, salir.

**Registracion y desregistracion:** finalizar procesos (sistema / sesion), registrar DLLs, Crystal Reports, QR en Rojo, TLB (SJ y FLEX), DCUBE.

**Herramientas TEC:** desactivar / reactivar DEP, comparar fechas UPDATES vs local, buscar archivos renombrados, quitar compatibilidad a ejecutables, mostrar unidades de red en Bejerman, lentitud de talonarios y de emision/impresion en RDP, inventario de fechas y versiones.

## Que deja en el equipo

Todo en `%TEMP%\ST2`:

- `ST2_<fecha>.log` - log de la sesion.
- `ST2_informe_sesion.txt` - informe de lo ejecutado (tambien se abre desde el menu 4).
- `ST2_respaldo_*.reg` - respaldo del registro antes de modificarlo (planilla tecnica, impresoras RDP).

## Mantenimiento

| Archivo | Rol |
|---------|-----|
| `ST2.ps1` | Codigo fuente. **Se edita aca.** |
| `ST2-PS.bat` | Entregable (cabecera CMD + script embebido). Se genera, no se edita a mano. |
| `rebuild-st2.ps1` | Regenera `ST2-PS.bat` desde `ST2.ps1`: valida la sintaxis, fuerza CRLF y verifica el resultado. |

Despues de tocar `ST2.ps1`:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\rebuild-st2.ps1
```

Subir `$script:ST2Version` en `ST2.ps1` cuando el cambio sea publicable.

## Notas

- La clave de acceso es un candado cosmetico: el script es legible y solo guarda su hash SHA256.
- Varias rutinas modifican el registro, permisos y firewall (planilla tecnica) o terminan procesos: leer la confirmacion en pantalla antes de aceptar.
- Ante un error de arranque, la herramienta muestra el motivo con una linea de diagnostico (usuario, admin, version) para poder reportarlo.
