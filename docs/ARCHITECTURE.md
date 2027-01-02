# Arquitectura

## Resumen

App Android en Flutter, para un usuario y sin internet. Todos los datos viven en un archivo JSON
en el almacenamiento privado de la app.

## Estructura actual

```
lib/
  main.dart           Arranque y las cuatro páginas
  animaciones.dart    Piezas de movimiento y la opción para quitarlas
  tema.dart           Colores, letras y preferencias de apariencia
  logo.dart           Lee, comprueba y recorta el logo de la iglesia
  modelos.dart        Datos y configuración inicial
  contabilidad.dart   Reglas contables (sin Flutter)
  almacen.dart        Estado, guardado, copias y respaldo
  adjuntos.dart       Soportes e informes como archivos aparte
  aportantes.dart     Directorio de aportantes
  extracto_banco.dart Lectura del CSV del banco y coincidencias (sin Flutter)
  bloqueo.dart        Huella o PIN del teléfono
  excel.dart          Exportación .xlsx
  pdf.dart            Informes y recibos
  formato.dart        Montos y fechas
  plataforma.dart     Si la app está en un iPhone o iPad
  avisos.dart         Avisos de la agenda en el dispositivo
  idioma.dart         Idioma en uso y traducción; idioma_en e idioma_fr son los diccionarios
  ui/                 Pantallas y formularios
    navegacion.dart   Página y vista abiertas
    piezas.dart       Piezas comunes: grupo, renglón, cifra, pie, barra de cuadre
    comunes.dart      Campos, avisos y confirmaciones
    adaptable.dart    Márgenes y columnas en pantallas anchas, y tamaño de la interfaz
    bienvenida.dart   Guía del primer arranque
    registrar.dart    Barra inferior y hoja «¿Qué va a registrar?»
    inicio, libro (movimientos, departamentos, cultos), informes, iglesia
    cierre.dart       Cierre del mes en cinco pasos
    analisis.dart     Gráficos del año
    vista_informe.dart  Vista previa con firmas antes de compartir el PDF
    configuracion.dart  Ajustes en filas; cada uno abre sus opciones en un panel
    recorte_logo.dart   Mover y acercar el logo antes de guardarlo
    acerca.dart       Versión, enlaces y licencias
    iconos.dart       Trazos de Hugeicons que se usan, y alguno propio
assets/fonts/         Seis letras para elegir; los PDF usan Archivo
test/                 Pruebas de reglas, montos, guardado, Excel y PDF; datos de ejemplo
dev.ps1               Tareas de desarrollo en Windows
app.json              Datos de la app: nombre, paquete, versión, desarrollador, repositorio
tool/                 app.dart (versión y notas), configurar_android.dart (carpeta android/) y
                      configurar_ios.dart (carpeta ios/)
.github/workflows/    checks (comprobaciones), build (APK) y release (publicación)
```

## Estructura objetivo

Se aplica en la fase 1 de [ROADMAP.md](ROADMAP.md), después de la primera compilación correcta,
para no mezclar errores de compilación con errores de la mudanza.

```
lib/
  main.dart
  app/          tema.dart, navegacion.dart
  dominio/      modelos/ (un archivo por entidad), contabilidad.dart
  datos/        almacen.dart, respaldo.dart, migraciones.dart
  servicios/    excel.dart, pdf/, compartir.dart
  comun/        formato.dart, widgets/
  funciones/    tablero/, registros/, departamentos/, conciliacion/,
                conteo/, informes/, ajustes/
```

**Regla de dependencias:** `dominio` no importa Flutter ni paquetes. `datos` y `servicios` usan
`dominio`. Las pantallas usan todo lo anterior, y nada importa pantallas.

Los formularios usan el mixin `AvisaAlSalir`: declaran sus `valores` y envuelven la pantalla con
`protegido`. Uno nuevo debe hacer lo mismo para avisar antes de descartar cambios.

Hoy las pantallas leen una variable global (`almacen`). En la fase 1 se pasa por constructor, para
poder probar pantallas con datos falsos. No hace falta un paquete de estado.

## Datos

- Archivo `tesoreria.json`: `{app, version, creado, datos}`.
- Respaldo exportado, `.tsrb`: 5 bytes de marca (`‰TSRB`), 1 de versión, 16 de sal, 12 de nonce, el JSON anterior
  cifrado con AES-256-GCM y 16 de comprobación. La versión 2 guardaba lo mismo en un JSON, y se sigue leyendo.
- `datos` tiene los datos de la iglesia y un "libro" por año.
- Cada libro: cuentas, conceptos, departamentos, categorías, ingresos, egresos, traslados,
  extractos, partidas en tránsito y conteos.
- **Dinero en centavos (`int`).** Nunca `double` para montos.
- Guardado: archivo temporal, copia `.bak` y renombrado. Una copia diaria, se conservan 7.
- Todo cambio de formato sube `version` y agrega una migración con su prueba.

## Reglas contables

| Regla | Definición |
| --- | --- |
| Impuesto | 0.20% (configurable) en cheque o transferencia desde banco, salvo exento |
| Reparto | Campo, Misión Mundial, Radio y otros destinos según el concepto; el resto es local |
| Departamentos | Porcentaje de lo local sin designar, o partida anual prorrateada |
| Gastos generales | Recibe el remanente y el impuesto de las remesas |
| Pendiente | Anterior + (campo + mundial + radio) − remesas |
| Identidad | Suma de cuentas = pendiente + fondos de departamentos |

La identidad se comprueba en las pruebas y en Inicio. Depende de que los saldos iniciales
cumplan la misma igualdad.

## Compilación

`app.json` es la única fuente de los datos de la app. `tool/app.dart` los copia a `pubspec.yaml` y a
`lib/datos_app.dart`; `checks.yml` falla si no coinciden. La etiqueta se deduce de la versión.

`android/` no se guarda en Git: la genera y la ajusta `tool/configurar_android.dart`. La clave de firma y `key.properties` nunca van al repositorio. Con `ios/` y `tool/configurar_ios.dart` es igual.

## Seguridad y privacidad

- El archivo local y las copias internas siguen en JSON sin cifrar. El formato v2 conserva
  el identificador del sobre y las reglas aplicadas a ingresos y egresos. Al leer v1 se toman
  las reglas disponibles en el libro y se mantienen separadas las líneas sin identificador.
- La exportación v2 envuelve el JSON en un archivo con sal aleatoria de 16 bytes y una caja
  AES-256-GCM (nonce de 12 bytes, contenido cifrado y etiqueta de 16 bytes). La clave se deriva
  con PBKDF2-HMAC-SHA256 y 600 000 iteraciones. La app no guarda la contraseña.
- El libro v3 agrega códigos de aportante y registros de gestión. Los lectores admiten v1 y
  v2 sin expedientes. La envoltura cifrada externa conserva su versión independiente.
- Los perfiles opcionales restringen las pantallas y operaciones de la app. La sesión se
  mantiene en memoria y se cierra tras el tiempo elegido en segundo plano (30 minutos de fábrica,
  el mismo de la huella). `lib/permisos.dart` dice qué puede cada rol y compara el libro antes y después
  de cada cambio, así que una pantalla no puede saltárselo. `lib/intentos.dart` limita los intentos de PIN
  y guarda la cuenta en `intentos.json`, fuera del libro y de los respaldos. Al restaurar se vuelve a pedir acceso si la copia contiene perfiles.
  El libro guarda una prueba cifrada por perfil. El almacenamiento local sigue legible para
  quien tenga acceso directo a los archivos. La bitácora forma parte del libro restaurable.
- Desde v5, los adjuntos e informes están en `adjuntos/`, con su SHA-256 como nombre. El libro guarda
  `adjunto:<sha256>`, y al leer se comprueba la huella. El archivo se escribe antes que el libro que lo
  menciona. Al abrir un libro v4 se migran, y se borran los que no menciona ningún libro ni copia
  interna. El respaldo exportado los lleva dentro, en base64.
- El bloqueo con huella o PIN es opcional y se guarda en el teléfono, no en el libro. Es una capa
  sobre el navegador de la app, no una ruta, para que ningún cierre de pantalla la quite. Por eso
  no se usa el gesto «atrás» predictivo. No cifra los archivos.
- `MainActivity` oculta el contenido en recientes. La genera `tool/configurar_android.dart`. En iOS lo hace `AppDelegate`, de `tool/configurar_ios.dart`.
- Android puede copiar los datos de apps a la cuenta de Google (`allowBackup`, activo por
  defecto). **Decisión:** se mantiene como segunda copia. Incluye nombres y montos, así que la
  cuenta de Google del teléfono debe estar protegida.

## Decisiones

| Decisión | Motivo | Revisar si |
| --- | --- | --- |
| JSON en un archivo | Un usuario, pocos miles de registros, respaldo simple | Guardar se vuelve lento |
| `.xlsx` propio | Menos dependencias | Se necesitan fórmulas o estilos |
| Traducción propia, con el español como clave | Tres idiomas, sin generar código; el libro no cambia. Ver [TRANSLATING.md](TRANSLATING.md) | Hay traductores externos |
| Un libro por año | Los porcentajes de un año no alteran otro | — |

## Agenda local

El formato v4 añade registros de programa, cambios de serie, actividad y preferencias.
Los libros anteriores conservan sus expedientes y abren sin programas. La clave de una ocurrencia
combina el identificador de serie y la fecha original. Posponerla conserva esa clave.
El cálculo de la recurrencia parte del día inicial para evitar que febrero desplace los meses siguientes.

La escritura de la confirmación y el movimiento usa una sola operación de Almacen. La proyección
solo consulta el libro. Los archivos de evidencia se incluyen en la copia cifrada. El archivo interno
sigue siendo legible para quien tenga acceso directo al almacenamiento de la aplicación.

La configuración de Android se aplica desde `tool/configurar_android.dart` tras generar el proyecto.
Se requiere Android SDK Platform 37 o posterior. El complemento de notificaciones utiliza alarmas
inexactas, la zona local del equipo y receptores para reinicios. La agenda es la fuente de las
fechas y los mensajes del sistema no contienen los datos de la actividad.
