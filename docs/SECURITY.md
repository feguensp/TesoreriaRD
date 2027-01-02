# Seguridad

Cómo avisar de un fallo de seguridad, qué protege la app y qué no. Los datos que guarda y quién los ve
están en la [política de privacidad](POLICY_PRIVACY.md).

## Versiones con soporte

Solo la última versión publicada recibe correcciones de seguridad. Antes de actualizar, haga un respaldo.

## Avisar de un fallo

Contacto: [issues de GitHub](https://github.com/feguensp/TesoreriaRD/issues). Son públicos, así que **no explique ahí el fallo**:

1. Si la pestaña *Security* del repositorio muestra **Report a vulnerability**, úselo. Ese aviso es privado.
2. Si no aparece, abra un *issue* con el título «Fallo de seguridad» y sin detalles. El desarrollador le
   indicará por dónde enviarlos en privado.

Al enviar los detalles:

- No publique el fallo antes de que haya una corrección.
- Indique la versión de la app, la versión de Android, los pasos para repetirlo y qué permite hacer.
- Use datos inventados. No envíe respaldos, capturas ni informes con nombres o montos reales.
- Nunca envíe la clave de un respaldo ni de la firma, ni el PIN de un perfil.

Interesa sobre todo lo que permita leer un respaldo sin su clave, hacer algo que el perfil no permite,
saltarse el bloqueo, cambiar registros sin dejar rastro en la bitácora o sacar datos del dispositivo.

## Qué protege los datos

| Medida | Qué hace | Dónde está |
| --- | --- | --- |
| Sin conexión | El APK publicado no pide permiso de Internet. No hay servidor ni cuentas en línea. Los enlaces de «Acerca de» los abre el navegador | `tool/configurar_android.dart` |
| Almacenamiento privado | Android impide que otras apps lean el libro, los adjuntos y las copias internas | `lib/almacen.dart` |
| Respaldo cifrado | AES-256-GCM. La clave se deriva con PBKDF2-HMAC-SHA256, 600 000 iteraciones y sal aleatoria de 16 bytes. El archivo `.tsrb` no se abre como texto, y cualquier cambio en él lo invalida | `lib/respaldo_seguro.dart` |
| Huella o PIN del dispositivo | Opcional. Se pide al abrir y al volver después del tiempo elegido | `lib/bloqueo.dart` |
| Perfiles con PIN | Opcionales. PIN de 4 dígitos. No se guarda: solo una prueba cifrada igual que el respaldo, con otra sal. Los perfiles de la 1.0.0 entran con su clave hasta cambiarla | `lib/almacen.dart` |
| Límite de intentos | Tras cinco fallos en un perfil, 30 segundos de espera. Cada fallo siguiente la duplica, hasta 15 minutos. Cerrar la app no la reinicia | `lib/intentos.dart` |
| Tiempo fuera de la app | De «siempre, al salir» a 4 horas; 30 minutos de fábrica. Vale para el bloqueo y para los perfiles. Si el sistema cierra la app, siempre se pide acceso | `lib/bloqueo.dart` |
| Permisos por rol | Se comprueban al guardar, comparando el libro antes y después, y no solo en los botones | `lib/permisos.dart` |
| Bitácora | Anota autor, valor anterior y valor nuevo de cada movimiento. Anular exige un motivo. También anota los cambios de perfiles y de PIN, y lo que exporta quien solo consulta | `lib/gestion.dart` |
| Adjuntos comprobados | Cada archivo lleva su SHA-256 como nombre, y se comprueba al leerlo | `lib/adjuntos.dart` |
| Vista de recientes | Oculta el contenido. En Android 12 y anteriores también impide las capturas de pantalla | `MainActivity` |
| Archivos temporales | Los informes y copias de la caché se borran al abrir la app | `lib/ui/comunes.dart` |

### Perfiles

| Rol | Puede |
| --- | --- |
| Tesorero | Todo, incluidos anular, cerrar meses, restaurar, administrar perfiles y eliminar los datos |
| Asistente de tesorería | Ver, registrar y exportar. No anula, no cierra meses, no cambia reglas ni hace respaldos |
| Primer anciano, director de Mayordomía, pastor y auditor | Ver y exportar todo, incluidos los aportes por persona. No modifican nada |
| Conteo | Registrar conteos y atender las tareas que tiene asignadas |
| Revisión | Consultar totales, saldos por departamento, cierres y cambios, sin aportes por persona. No modifica ni exporta |

Sin perfiles, quien abra la app tiene acceso completo. Con perfiles, siempre queda al menos un tesorero.

Un tesorero puede poner un PIN nuevo a cualquier perfil. Si solo hay uno y olvida el suyo, lo restablece con la
huella o el bloqueo del dispositivo. El cambio queda en la bitácora.

## Qué no protege

- **El libro no está cifrado en el dispositivo.** Tampoco los adjuntos ni las copias internas. Los protegen
  el aislamiento y el cifrado de Android. Con acceso de administrador (*root*) se pueden leer.
- **La huella, el PIN y los perfiles son controles de la app.** No cifran nada. Quien pueda leer los archivos
  no los necesita.
- **Un PIN de 4 dígitos solo tiene 10 000 combinaciones.** El límite de intentos lo protege dentro de la app. Quien
  tenga los archivos, o un respaldo y su clave, puede probarlas todas. No use el PIN del teléfono ni el del banco.
- **El bloqueo del dispositivo también protege el perfil del tesorero.** Si hay un solo tesorero, quien pueda
  desbloquear el dispositivo puede restablecer su PIN. Con dos tesoreros, esa opción no aparece.
- **La bitácora no es a prueba de manipulación.** Forma parte del libro: quien pueda modificar el archivo
  puede modificarla, y restaurar un respaldo la sustituye.
- **Los PDF, Excel y CSV salen sin cifrar.** Solo el respaldo lleva clave.
- **La clave del respaldo no se puede recuperar.** La app no la guarda.
- **Los respaldos antiguos sin cifrar se siguen aceptando.** Restaure solo archivos de origen conocido.
- **Android puede copiar los datos a la cuenta de Google del dispositivo.** Se mantiene a propósito como
  segunda copia. Su protección depende de esa cuenta. En un iPhone ocurre lo mismo con iCloud.

## Recomendaciones para la tesorería

1. Ponga PIN o huella al dispositivo y active **Iglesia > Aplicación > Seguridad > Huella o PIN al abrir**.
2. Si varias personas usan el dispositivo, cree un perfil para cada una, con el rol mínimo que necesite, y no
   compartan el PIN. Elija **Dispositivo compartido** en **Volver a pedir acceso**.
3. No comparta el PIN del teléfono con quien no deba entrar como tesorero.
4. Haga respaldos con frecuencia y guárdelos fuera del dispositivo. Guarde la clave en otro lugar.
5. Active la verificación en dos pasos en la cuenta de Google del dispositivo.
6. Instale el APK solo desde las publicaciones del repositorio oficial.
7. Antes de entregar o vender el dispositivo, haga un respaldo y use **Iglesia > Eliminar todos los datos**.

### Si se pierde el dispositivo

1. Bloquéelo o bórrelo a distancia con el servicio de Google para encontrar dispositivos.
2. Cambie la contraseña de la cuenta de Google.
3. Restaure el último respaldo en otro dispositivo.
4. Informe a la junta de la iglesia: el libro contiene nombres y montos de los aportantes.

## Para quien desarrolla

### Firma de la app

- `tesoreria.jks` y `key.properties` nunca van al repositorio. `.gitignore` los excluye, junto con `android/`.
- En GitHub la firma está en los secretos `KEYSTORE_BASE64`, `KEYSTORE_PASSWORD` y `KEY_ALIAS`. Solo los
  recibe el paso que los usa, y los archivos se borran al terminar.
- Guarde una copia de la clave y de su contraseña fuera del equipo. Sin ellas no se puede actualizar la app
  instalada.
- Si la clave se filtra, borre los secretos, deje de publicar con ella y avise a las iglesias. Pasar a otra
  clave obliga a desinstalar, y eso borra los datos: cada iglesia debe hacer antes un respaldo.

### Antes de publicar un cambio

- No agregue el permiso de Internet, analítica ni servicios externos sin actualizar este documento y la
  política de privacidad.
- Revise los permisos que trae cada dependencia nueva. `pubspec.lock` fija las versiones, y el APK se compila
  con `--enforce-lockfile`.
- Fije las acciones de GitHub por commit, no por etiqueta.
- Use datos inventados en las pruebas, las capturas y los ejemplos.
- No escriba nombres, montos ni claves en los mensajes de depuración ni en los avisos de Android.
- Si cambia el cifrado, suba la versión del formato y siga leyendo las anteriores.
