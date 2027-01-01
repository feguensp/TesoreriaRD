# Registro de cambios

Formato basado en [Keep a Changelog](https://keepachangelog.com/es-ES/1.1.0/).
Versiones según [SemVer](https://semver.org/lang/es/).

## [Sin publicar]

### Añadido
- Registro de ingresos, egresos y traslados entre departamentos y cuentas.
- Tablero, departamentos, conciliación, remesas, conteo del sábado y apertura de año.
- Informes PDF, recibos, exportación a Excel, respaldo y restauración.
- Pruebas de las reglas contables con datos de ejemplo.
- Flujo de GitHub Actions para el APK.
- Documentación de arquitectura, diseño y plan.

- Nombre de la app: Tesorería ACD (paquete `tesoreria_acd`).
- Icono y mockups en `images/`.
- Script `dev.ps1` con las tareas de desarrollo.

### Corregido
- Los montos con coma decimal se multiplicaban por 100. Lo dudoso ahora se rechaza con un aviso.
- Al cambiar de año, las fechas de banco ya no pasan a otra partida ni se pierden.
- Si los datos se dañan, se pueden recuperar las copias internas.

### Problemas conocidos
- Ver la lista en [docs/ROADMAP.md](docs/ROADMAP.md).
