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
- Nunca envíe la clave de un respaldo, de un perfil ni de la firma.

Interesa sobre todo lo que permita leer un respaldo sin su clave, hacer algo que el perfil no permite,
saltarse el bloqueo, cambiar registros sin dejar rastro en la bitácora o sacar datos del dispositivo.

## Qué protege los datos

| Medida | Qué hace | Dónde está |
| --- | --- | --- |
| Sin conexión | El APK publicado no pide permiso de Internet. No hay servidor ni cuentas en línea. Los enlaces de «Acerca de» los abre el navegador | `tool/configurar_android.dart` |
| Almacenamiento privado | Android impide que otras apps lean el libro, los adjuntos y las copias internas | `lib/almacen.dart` |
| Respaldo cifrado | AES-256-GCM. La clave se deriva con PBKDF2-HMAC-SHA256, 600 000 iteraciones y sal aleatoria de 16 bytes | `lib/respaldo_seguro.dart` |
| Huella o PIN | Opcional. Se pide al abrir y tras cinco minutos fuera de la app | `lib/bloqueo.dart` |
| Perfiles | Opcionales, con clave de 12 caracteres o más. La sesión se cierra tras una hora fuera de la app | `lib/almacen.dart` |
| Bitácora | Anota autor, valor anterior y valor nuevo de cada movimiento. Anular exige un motivo | `lib/gestion.dart` |
| Adjuntos comprobados | Cada archivo lleva su SHA-256 como nombre, y se comprueba al leerlo | `lib/adjuntos.dart` |
| Vista de recientes | Oculta el contenido. En Android 12 y anteriores también impide las capturas de pantalla | `MainActivity` |
| Archivos temporales | Los informes y copias de la caché se borran al abrir la app | `lib/ui/comunes.dart` |

### Perfiles

| Perfil | Puede |
| --- | --- |
| Tesorería | Todo, incluidos exportar, restaurar, crear perfiles y eliminar los datos |
| Conteo | Registrar conteos y atender las tareas que tiene asignadas |
| Revisión | Consultar totales, saldos por departamento, cierres y cambios. No modifica ni exporta |

Sin perfiles, quien abra la app tiene acceso completo.

## Qué no protege

- **El libro no está cifrado en el dispositivo.** Tampoco los adjuntos ni las copias internas. Los protegen
  el aislamiento y el cifrado de Android. Con acceso de administrador (*root*) se pueden leer.
- **La huella, el PIN y los perfiles son controles de la app.** No cifran nada. Quien pueda leer los archivos
  no los necesita, y puede probar claves de perfil sin límite.
- **La bitácora no es a prueba de manipulación.** Forma parte del libro: quien pueda modificar el archivo
  puede modificarla, y restaurar un respaldo la sustituye.
- **Los PDF, Excel y CSV salen sin cifrar.** Solo el respaldo lleva clave.
- **La clave del respaldo no se puede recuperar.** La app no la guarda.
- **Los respaldos antiguos sin cifrar se siguen aceptando.** Restaure solo archivos de origen conocido.
- **Android puede copiar los datos a la cuenta de Google del dispositivo.** Se mantiene a propósito como
  segunda copia. Su protección depende de esa cuenta. En un iPhone ocurre lo mismo con iCloud.

## Recomendaciones para la tesorería

1. Ponga PIN o huella al dispositivo y active **Iglesia > Aplicación > Seguridad > Huella o PIN al abrir**.
2. Si varias personas usan el dispositivo, cree un perfil para cada una y no comparta claves.
3. Haga respaldos con frecuencia y guárdelos fuera del dispositivo. Guarde la clave en otro lugar.
4. Active la verificación en dos pasos en la cuenta de Google del dispositivo.
5. Instale el APK solo desde las publicaciones del repositorio oficial.
6. Antes de entregar o vender el dispositivo, haga un respaldo y use **Iglesia > Eliminar todos los datos**.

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
