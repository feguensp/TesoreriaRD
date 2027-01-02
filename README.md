<h1 align="center"><img src="images/banner.png" alt="Tesorería RD" width="100%"></h1>

<p align="center">
  <strong>La tesorería de la iglesia local, en el teléfono y sin internet.</strong><br>
  Sobres y cultos • Fondos por departamento • Conciliación bancaria • Informes en PDF
</p>

<p align="center">
  <a href="../../releases"><img src="https://img.shields.io/badge/Android-7.0%20o%20superior-2DCAA4?style=flat-square&logo=android&logoColor=white" alt="Android 7.0 o superior"></a>
  <a href="docs/DEVELOPMENT.md"><img src="https://img.shields.io/badge/Flutter-3.50-12263F?style=flat-square&logo=flutter&logoColor=white" alt="Flutter 3.50"></a>
  <a href="docs/TRANSLATING.md"><img src="https://img.shields.io/badge/Idiomas-es%20%7C%20en%20%7C%20fr-FFBC45?style=flat-square" alt="Idiomas: español, inglés y francés"></a>
  <a href="LICENCE"><img src="https://img.shields.io/badge/Licencia-MIT-blue.svg?style=flat-square" alt="Licencia MIT"></a>
</p>

<p align="center">
  <a href="../../releases"><strong>📥 Descargar</strong></a> •
  <a href="user_guide/README.md"><strong>📖 Guía de usuario</strong></a> •
  <a href="CHANGELOG.md"><strong>📋 Cambios</strong></a> •
  <a href="docs/DEVELOPMENT.md"><strong>🛠️ Desarrollo</strong></a>
</p>

---

## ¿Qué es Tesorería RD?

Tesorería RD es una **app gratuita y de código abierto** para llevar el libro de tesorería de una iglesia adventista local en la República Dominicana. Separa lo que es de la iglesia de lo que se envía al campo, reparte los fondos entre los departamentos y avisa si el libro no cuadra. Los datos se guardan en el dispositivo: no hay servidor ni cuentas en línea.

<p align="center">
  <img src="images/pantallas/10-tablet.png" alt="Inicio en una tablet, con la barra de cuadre, lo que falta por hacer y la agenda" width="800">
</p>

> [!NOTE]
> Las pruebas automáticas pasan, pero falta validar el flujo completo en un teléfono Android. Haga respaldos desde el primer día.

> Es un proyecto independiente, no una app oficial de la Iglesia Adventista del Séptimo Día.

---

## Pantallas

Capturas con datos de ejemplo.

| Inicio | Libro | Nuevo sobre |
| :---: | :---: | :---: |
| <img src="images/pantallas/1-inicio.png" alt="Inicio con el dinero, la barra de cuadre y lo que falta por hacer" width="240"> | <img src="images/pantallas/2-libro.png" alt="Movimientos del mes agrupados por día" width="240"> | <img src="images/pantallas/3-nuevo-sobre.png" alt="Un sobre con diezmo y ofrenda, y cuánto va a la iglesia y al campo" width="240"> |

| Fondos | Cuentas | Informe mensual |
| :---: | :---: | :---: |
| <img src="images/pantallas/4-fondos.png" alt="Saldo y gasto de cada departamento" width="240"> | <img src="images/pantallas/8-cuentas.png" alt="Saldo de las cajas y los bancos" width="240"> | <img src="images/pantallas/5-informe-mensual.png" alt="Vista previa del informe con membrete y firmas" width="240"> |

| Análisis | Guía de bienvenida | Modo oscuro |
| :---: | :---: | :---: |
| <img src="images/pantallas/6-analisis.png" alt="Gráficos del año" width="240"> | <img src="images/pantallas/7-bienvenida.png" alt="Último paso de la guía: los saldos iniciales" width="240"> | <img src="images/pantallas/9-inicio-oscuro.png" alt="Inicio en modo oscuro" width="240"> |

---

## Funciones

### ✉️ Sobres y cultos
- Un sobre por persona con diezmo, ofrenda y otros conceptos; la app reparte cada uno entre la iglesia y el campo
- Directorio de aportantes con código, recibo en PDF y aviso si el número se repite
- Conteo de billetes y monedas por culto, que se cuadra con sus sobres
- Depósitos parciales o completos, con lo que falta por depositar

### 💸 Gastos y fondos
- Impuesto bancario calculado en cheques y transferencias, con opción de exento
- Departamentos por porcentaje o por partida anual; lo que sobra va a gastos generales
- Traslados entre cuentas y entre departamentos
- Presupuesto anual y solicitudes de gasto para la junta, con soportes en PDF o foto

### 🏦 Bancos
- Un libro nuevo trae Banco Popular; Banreservas y la Asociación Fiduciaria Dominicana de los Adventistas se agregan con un toque, y cualquier otra a mano
- Conciliación a mano o con el estado de cuenta en CSV
- Partidas en tránsito, también de un año a otro

### 📊 Cierre e informes
- Cierre del mes guiado en cinco pasos: cultos, bancos, cotejo con el campo, remesa e informe
- Informes en PDF con membrete, logo de la iglesia local y firmas del tesorero y del primer anciano; Mayordomía y diácono son opcionales
- Análisis del año con gráficos, estado de aportes por persona y libro completo en Excel

### 🗓️ Agenda
- Tareas y movimientos programados, con plantillas y avisos en el teléfono
- Proyección del saldo a 7, 30 o 90 días, o al cierre del año

### 🔐 Privacidad y seguridad
- Sin conexión: la app publicada no pide permiso de internet
- Respaldos cifrados con una clave que solo usted conoce
- Perfiles con PIN y un rol para cada persona, y huella o bloqueo del teléfono al abrir
- Bitácora de cambios, y meses cerrados que solo se corrigen al reabrirlos con un motivo

### 🎨 Interfaz
- Modo claro, oscuro o el del sistema; seis letras y tamaño ajustable
- Diseño para teléfonos y tablets de hasta 12 pulgadas
- Animaciones suaves que se pueden desactivar

### 🌐 Idiomas

Español, inglés y francés, también en los PDF, el Excel y los avisos. Los nombres que usted escribe no se traducen. Consulte [Traducciones](docs/TRANSLATING.md) para agregar o mejorar un idioma.

---

## Descargar

Baje el archivo `tesoreria-rd-vX.Y.Z.apk` de la [página de versiones](../../releases), ábralo en el teléfono y acepte la instalación. Necesita Android 7.0 o superior.

Al abrirla, una guía de cinco pasos pide los datos de la iglesia, las firmas, el reparto de la ofrenda, los departamentos y los saldos iniciales. Se puede saltar y completar después. Si ya usaba la app, elija **importar un respaldo**.

> [!IMPORTANT]
> Al desinstalar la app se borran sus datos. [Haga un respaldo](user_guide/respaldo.md) cada semana y guárdelo fuera del teléfono. Si pierde su clave, no se puede abrir.

La app no incluye el logo oficial de la Iglesia Adventista, porque no se puede distribuir sin permiso. Cada iglesia puede subir el suyo.

### Compilar desde el código

Necesita [Flutter](https://docs.flutter.dev/get-started/install) 3.50 y Android Studio. En PowerShell:

```powershell
git clone https://github.com/feguensp/TesoreriaRD.git
cd TesoreriaRD
.\dev.ps1 deps      # instalar dependencias
.\dev.ps1 test      # pruebas
.\dev.ps1 run       # ejecutar en el teléfono
.\dev.ps1 apk       # construir el APK
```

La firma, la compilación en GitHub y la publicación de versiones están en [Desarrollo](docs/DEVELOPMENT.md).

---

## Arquitectura

| Componente | Tecnología |
|------------|------------|
| **App** | Flutter y Dart, Material 3 |
| **Datos** | Un archivo JSON en el almacenamiento privado de la app |
| **Respaldo** | AES-256-GCM, con la clave derivada por PBKDF2 |
| **Informes** | PDF y Excel generados en el teléfono |
| **Publicación** | GitHub Actions |

La versión para iPhone y iPad está preparada, pero todavía no se ha probado ni publicado.

Más detalles en [Arquitectura](docs/ARCHITECTURE.md).

---

## Contribuir

Se agradecen los avisos de errores, las ideas y las traducciones:

1. Lea [Desarrollo](docs/DEVELOPMENT.md) y las [pautas de diseño](docs/DESIGN.md)
2. Para agregar un idioma, siga [Traducciones](docs/TRANSLATING.md)
3. Si encuentra un fallo de seguridad, no abra un aviso público: siga [Seguridad](docs/SECURITY.md)

Use siempre datos inventados en avisos y capturas.

---

## Documentación

| Documento | Contenido |
|-----------|-----------|
| [Guía de usuario](user_guide/README.md) | Uso de la app, paso a paso |
| [Desarrollo](docs/DEVELOPMENT.md) | Probar, compilar, firmar y publicar |
| [Arquitectura](docs/ARCHITECTURE.md) | Estructura, datos, reglas y decisiones |
| [Diseño](docs/DESIGN.md) | Pautas de diseño y auditoría de la interfaz |
| [Traducciones](docs/TRANSLATING.md) | Agregar o corregir idiomas |
| [Seguridad](docs/SECURITY.md) | Avisar de un fallo, protecciones y límites |
| [Privacidad](docs/POLICY_PRIVACY.md) | Política de privacidad |
| [Plan](docs/ROADMAP.md) | Errores conocidos y plan por fases |
| [Cambios](CHANGELOG.md) | Cambios por versión |

---

<p align="center">
  Licencia MIT © <a href="https://github.com/feguensp">Feguens Poitevien</a>
</p>
