<p align="center"><img src="images/icono.png" alt="Icono: una T cuyo travesaño es la barra de cuadre" width="128"></p>

# Tesorería ACD (Android)

App local (sin internet) con las reglas del libro de Excel: ingresos por sobre, egresos con
impuesto bancario, departamentos por porcentaje o partida, traslados, conciliación, remesas,
conteo del sábado, informes PDF, exportación a Excel, recibos y respaldo.

> **Estado**. Pruebas locales de Flutter disponibles. Falta validar el flujo completo en Android.

## Pantallas

Son **mockups del diseño propuesto** en [docs/DESIGN.md](docs/DESIGN.md), con datos de ejemplo.
La app actual todavía no se ve así.

| Tablero | Nuevo sobre | Departamentos |
| :---: | :---: | :---: |
| <img src="images/pantallas/1-tablero.png" alt="Tablero con la barra de cuadre" width="240"> | <img src="images/pantallas/3-nuevo-sobre.png" alt="Formulario de un sobre con varios conceptos" width="240"> | <img src="images/pantallas/4-departamentos.png" alt="Saldo de cada departamento" width="240"> |

Más pantallas: [Registros](images/pantallas/2-registros.png), [Informes](images/pantallas/5-informes.png)
y [Conciliación](images/pantallas/6-conciliacion.png).

## Comandos rápidos

En PowerShell, desde la carpeta del proyecto, `.\dev.ps1` muestra todas las tareas.

```powershell
.\dev.ps1 deps      # instalar dependencias
.\dev.ps1 test      # pruebas
.\dev.ps1 run       # ejecutar en el teléfono
.\dev.ps1 apk       # construir el APK
```

Si Windows bloquea el script, ejecútelo así, que solo afecta esa vez:
`powershell -ExecutionPolicy Bypass -File .\dev.ps1 test`

## Documentación

| Archivo | Contenido |
| --- | --- |
| [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) | Estructura, datos, reglas y decisiones |
| [docs/DESIGN.md](docs/DESIGN.md) | Pautas de diseño y auditoría de la interfaz |
| [docs/ROADMAP.md](docs/ROADMAP.md) | Errores conocidos y plan por fases |
| [CHANGELOG.md](CHANGELOG.md) | Cambios por versión |
| [LICENCE](LICENCE) | Licencia MIT |

## Antes de usarla con datos reales: la firma

Android solo permite **actualizar** una app si la nueva versión está firmada con la misma clave.
Con otra clave hay que desinstalar, y al desinstalar se borran los datos. Cree la clave una sola
vez y guárdela (junto con su contraseña) en un lugar seguro. **No la suba a GitHub.**

En PowerShell, desde la carpeta del proyecto (`keytool` viene con Android Studio, normalmente en
`C:\Program Files\Android\Android Studio\jbr\bin`):

```powershell
& "C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe" -genkeypair -v -keystore tesoreria.jks -keyalg RSA -keysize 2048 -validity 10000 -alias tesoreria
```

## Compilar en su PC

Necesita Flutter 3.50 instalado y el plugin de Flutter en Android Studio.

```powershell
flutter create --platforms=android --org com.tesoreriaacd --project-name tesoreria_acd .
dart run tool/configurar_android.dart
flutter pub get
flutter test
```

Copie `tesoreria.jks` dentro de `android\` y cree `android\key.properties`:

```
storeFile=tesoreria.jks
storePassword=SU_CONTRASEÑA
keyPassword=SU_CONTRASEÑA
keyAlias=tesoreria
```

Luego:

```powershell
flutter build apk --release
```

El APK queda en `build\app\outputs\flutter-apk\app-release.apk`.

## Compilar en GitHub

El flujo que genera el APK es `.github\workflows\release.yml`.

1. Suba esta carpeta a un repositorio **privado** (con GitHub Desktop: *Add existing repository*,
   *Publish*, marcando *Keep this code private*).
2. Convierta la clave a texto y cópiela al portapapeles:
   ```powershell
   [Convert]::ToBase64String([IO.File]::ReadAllBytes("$PWD\tesoreria.jks")) | Set-Clipboard
   ```
3. En GitHub: *Settings > Secrets and variables > Actions > New repository secret*. Cree:
   `KEYSTORE_BASE64` (lo copiado), `KEYSTORE_PASSWORD` y `KEY_ALIAS` (`tesoreria`).
4. Pestaña *Actions > Compilar APK > Run workflow*. Al terminar, descargue `tesoreria-acd-apk`.

Use siempre la misma clave en su PC y en GitHub para poder instalar uno encima del otro.

## Primeros pasos en la app

1. **Más > Datos de la iglesia**: revise nombre, impuesto (0.20%) y lo pendiente por remitir.
2. **Más > Cuentas** y **Departamentos**: escriba los saldos iniciales. La suma de las cuentas debe
   ser igual a lo pendiente por remitir más los saldos de los departamentos (Tablero: Cuadrado).
3. Registre en **Registros** con el botón `+`.
4. **Más > Respaldo**: haga un respaldo cada semana y guárdelo fuera de la app.

La app empieza en el año 2027. No importa el libro de Excel: los movimientos se escriben en la app.

## Apariencia

En **Más → Ajustes → Apariencia**, elija **Sistema**, **Claro** u **Oscuro**.
Sistema sigue el modo del teléfono y es la opción inicial. El cambio se aplica al instante
y se guarda en el dispositivo para todos los perfiles. Restaurar un libro no cambia el tema.
También puede abrir Ajustes desde la pantalla de acceso.

## Huella o PIN

En **Más → Ajustes → Seguridad**, active **Huella o PIN al abrir**. Usa el bloqueo de pantalla del
teléfono, así que este debe tener uno. Se vuelve a pedir tras cinco minutos fuera de la app, sin
perder el formulario abierto. Es independiente de los perfiles, cuya sesión caduca tras una hora.

## Aportantes y recibos

Al registrar un sobre, escriba el nombre y elija a la persona en la lista: el código se completa solo.
Si es nueva, deje activado **Agregar al directorio**. Para corregir nombres o dejar de sugerir a
alguien, abra **Más → Directorio de aportantes**.

La app avisa si el número de recibo ya existe o si una «Ofrenda designada» no tiene departamento.
En ese caso puede corregirlo o guardar de todos modos.

## Importar el estado de cuenta

1. Descargue del banco el estado de cuenta en **CSV**. Si solo ofrece Excel, ábralo y guárdelo como CSV.
2. Abra **Más → Conciliación bancaria**, elija la cuenta y toque **Importar estado de cuenta (CSV)**.
3. Si la app no reconoce las columnas, indíquelas.
4. Revise las propuestas. Las claras vienen marcadas; las dudosas, no.
5. Toque **Conciliar**. Nada cambia en el libro antes de ese paso.

Los movimientos del banco que no están en la app se muestran para que los registre.
Puede importar el mismo archivo otra vez: lo ya conciliado no se repite.

## Agenda de tesorería

Abra **Agenda** desde el tablero o desde **Más**. El botón **+** permite elegir una plantilla,
crear una tarea o programar un ingreso o egreso. Las plantillas son sugerencias editables.
Confirme los plazos con su Asociación y su junta.

### Dos ejemplos

- **Estado de cuenta mensual**. Elija **+ → Plantilla → Descargar estado de cuenta bancario**.
  Seleccione el banco y la primera fecha límite. Si el estado de enero se descarga el 5 de
  febrero, use el 5 de febrero. Elija frecuencia mensual, avisos de tres días, un día y el mismo
  día, y guarde. Al completar la tarea puede adjuntar el PDF. Cree otra serie para cada banco.
- **Informe trimestral**. Elija **Presentar informe trimestral a la iglesia**. La plantilla propone
  el último día del trimestre. Para el último sábado del trimestre, seleccione un sábado del mes
  en que presentará el primer informe, elija **Trimestral** y **Último día de semana elegido**.
  Confirme la tarea cuando haya presentado el informe.

Toque una fecha pendiente para completarla, posponerla, iniciar el trabajo, editar esa vez
u omitirla con motivo. Los cambios quedan en **Historial**. **Series** permite pausar, reanudar
o sustituir la programación desde hoy. Las fechas anteriores conservan su estado.
Una tarea marcada como obligatoria impide cerrar el mes mientras esté pendiente.
Los auxiliares de conteo pueden consultar sus tareas asignadas y actualizar su estado.
Los soportes admiten PDF, JPG o PNG de hasta 3 MB. Evite incluir datos sensibles en títulos y notas.

### Ingresos y egresos programados

Seleccione cuenta, concepto o categoría, departamento, método y frecuencia. El monto puede
ser fijo, variable, estimado o el promedio de importes confirmados de la serie. Para registrar
el movimiento toque **Confirmar movimiento**, indique la fecha real en el libro abierto y
revise el importe. Si ya existe un movimiento del mismo mes, cuenta, concepto e importe,
puede vincularlo. Para uno nuevo indique el recibo o comprobante. Registre las remesas
mediante el flujo de remesas habitual.

**Proyección** estima el saldo hasta 7, 30 o 90 días, o al cierre del año del libro. Parte
del saldo registrado, descuenta lo pendiente por remitir e incorpora los movimientos previstos
con monto, incluido el impuesto estimado. No incluye atrasos ni importes desconocidos.
El saldo incluye fondos designados que solo pueden usarse para sus fines.
**Alertas** recalcula las obligaciones contables del libro. Una alerta se retira al resolverse
su causa. Las tareas manuales conservan su propio estado.

### Avisos del teléfono

En **Agenda → Preferencias**, active las notificaciones y acepte el permiso de Android.
Se puede ajustar el sonido, el horario de silencio y los tipos de actividad. Los mensajes
son genéricos y las horas aproximadas. Los avisos que coinciden se agrupan. La app programa
hasta 180 horarios en los próximos 370 días y hasta 30 días de insistencia por vencimiento.
Abra la app con regularidad para renovar esos horarios. Al abrirla, reanudarla o modificar
los datos se actualiza la programación. Sin permisos, la agenda sigue funcionando en la app.

## Operación por culto y por mes

Las funciones se abren en **Más**. Trabajan en el teléfono sin conexión.

1. **Perfiles locales**. En un equipo compartido, cree primero un perfil de Tesorería y luego
   los de Conteo y Revisión. Si omite este paso, el equipo continúa en modo de un solo usuario
   con acceso completo. Guarde las claves en un lugar seguro. Cierre sesión desde **Más** antes
   de entregar el teléfono. Las claves de perfil son independientes de la clave del respaldo.
2. **Lotes y depósitos**. Use un conteo por culto. Registre la ofrenda suelta como ingreso sin
   aportante. Seleccione los sobres completos del día e indique dos responsables distintos.
   Los nombres documentan la revisión sin exigir dos inicios de sesión. Revise antes de confirmar.
   Los registros vinculados quedan protegidos. Deposite el efectivo en uno o varios traslados
   desde caja al banco. El dinero transferido directamente al banco queda fuera del efectivo.
3. **Cotejo semanal**. Seleccione el inicio de siete días, el concepto, el código del campo y el
   importe reportado. Repita por concepto. El CSV incluye la última comparación guardada de
   cada concepto sin nombres. Si cambia un ingreso, vuelva a cotejarlo. No hay conexión con Ecclesia 7.
4. **Expedientes de remesa**. Registre cada pago una vez como egreso de remesa y vincúlelo
   al período de origen. Para pagar diciembre en enero, abra el libro de enero. Use un egreso
   por período y comprobante. Registre el acuse cuando responda el campo.
5. **Presupuesto de junta** y **Solicitudes de gasto**. Registre el presupuesto anual con acta.
   Adjunte un PDF, JPG o PNG de hasta 3 MB por solicitud. Rechazar conserva la solicitud.
   Aprobar y pagar registra el egreso de caja de inmediato. Para pagos bancarios use el formulario
   de egresos habitual.
6. **Estado individual**. Asigne el mismo código a todos los sobres de una persona y códigos
   distintos a homónimos. Seleccione el intervalo de meses y verifique el destinatario del PDF.
   Los aportes sin nombre o código quedan fuera del estado.
7. **Bitácora** y **Cierres mensuales**. Para anular un movimiento libre, ábralo y registre el
   motivo. No se pueden anular directamente movimientos vinculados a expedientes confirmados.
   Al cerrar, se conserva el PDF y se protegen los saldos y registros acumulados hasta ese mes.
   Reabra los cierres posteriores primero y documente el motivo de cada reapertura.

Antes de actualizar, guarde un respaldo. El formato local v5 incluye agenda, perfiles, historial,
actas, soportes e informes. Las copias anteriores no incluyen estos datos. Una restauración
reemplaza el libro completo y recupera también los perfiles que tenía al exportarse.

## Reinstalar la app

Instale el APK, abra **Más > Respaldo y restauración > Restaurar desde un archivo** y elija su
último respaldo (`Respaldo_Tesoreria_AAAA-MM-DD.json`). Los nuevos respaldos requieren la clave de al menos
12 caracteres elegida al exportar. Guárdela por separado. Si la pierde, no podrá abrir el archivo.
La app también lee respaldos v1 sin clave. Proteja esos archivos porque contienen nombres y montos.
