# Registro de cambios

Formato basado en [Keep a Changelog](https://keepachangelog.com/es-ES/1.1.0/).
Versiones según [SemVer](https://semver.org/lang/es/).

## [Sin publicar]

## [1.1.0] - 2027-01-01

### Añadido

- El campo se elige en una lista con los seis de la Unión Dominicana, o se escribe otro.
- Radio Amanecer empieza en 3 % para la Asociación Central Dominicana y en 0 % para los demás campos. Al cambiar de campo, la app propone el porcentaje.
- Otros destinos para la ofrenda, con nombre y porcentaje. Salen en la remesa, el PDF y el Excel.
- Departamento de Dorcas, que recibe la ofrenda de acción social en los libros nuevos.
- Fondo temporal de Construcción, que recibe lo de pro-templo mientras la iglesia construye.
- Tipos de cuenta: efectivo, de ahorro, corriente y de inversión. Las tres últimas funcionan como banco.
- Icono y color en cada categoría de gasto, a elegir entre 42 iconos y 12 colores, y color en cada concepto de ingreso. Se ven en las listas, los movimientos y los gráficos.
- Ficha de cada aportante, con sus sobres, el total y filtros por año, meses y concepto.
- Agregar varios aportantes a la vez: se pega una lista o se importa un archivo `.txt`, `.csv` o `.xlsx`, y se revisa antes de guardar.
- Nombre y apellido por separado y fecha de registro. «Revisar apellidos» propone la división de los nombres ya guardados y solo cambia los que usted marque.
- Cada aportante es miembro o visita, y está activo o inactivo. De fábrica, miembro activo. Un inactivo no se sugiere al registrar un sobre; si se escribe su nombre completo, el sobre lleva su código. El directorio se filtra por ambos datos.
- El directorio se ordena por nombre, apellido, código o fecha, y se filtra.
- El tesorero y el primer anciano entran al directorio al guardar sus nombres.
- Roles nuevos: asistente de tesorería, primer anciano, director de Mayordomía, pastor y auditor. Todos ven y exportan. Solo el tesorero y el asistente registran, y solo el tesorero anula, cierra meses, cambia reglas y administra perfiles.
- Lo que exporta quien solo consulta queda en la bitácora.
- Los perfiles se editan y se eliminan, con sus tareas a salvo, y siempre queda un tesorero.
- Límite de intentos al entrar: tras cinco fallos hay que esperar, cada vez más, hasta 15 minutos.
- Se elige cuánto tarda la app en volver a pedir acceso, desde «al salir» hasta 4 horas.
- Se elige la hora del aviso de pendientes, que antes era siempre a las 8:00. Si cae en el horario de silencio, la pantalla dice cuándo llegará.
- El logo se puede mover y acercar antes de guardarlo.
- «Acerca de», con la versión, el desarrollador, las licencias y enlaces a la privacidad, la seguridad y el reporte de errores. Los enlaces se abren en el navegador; la app sigue sin permiso de internet.

### Cambiado

- En Iglesia > Aplicación, cada ajuste es una fila con su valor actual y abre sus opciones en un panel.
- El logo se ve en círculo dentro de la app. En los informes sigue cuadrado.
- Los perfiles entran con un PIN de 4 dígitos. Las claves de la 1.0.0 siguen sirviendo hasta cambiarlas. La clave del respaldo no cambia.
- La huella y los perfiles vuelven a pedir acceso tras el mismo tiempo, 30 minutos de fábrica. Antes eran 5 minutos y 1 hora.
- Al guardar un sobre, el formulario queda listo para el siguiente, con la misma fecha, cuenta y método. El recibo se comparte desde el aviso.
- El departamento solo se pide en los conceptos que no tienen destino.
- Los sobres se muestran como S-0001, para no confundirlos con los aportantes (A001). El número guardado no cambia.
- El estado de aportes se prepara buscando a la persona, y la verificación muestra su nombre, código, período y total.
- En los libros nuevos, el Fondo de Inversión va a gastos generales. Los libros existentes no cambian.
- Las cuentas «Banco» siguen igual, y la app pide elegir si son de ahorro, corriente o de inversión.
- El icono, el color y la clase de cuenta de banco se pueden cambiar con meses cerrados, sin reabrirlos.
- En los libros nuevos, «Ofrendas de predicadores / honorarios» se separa en «Ofrendas para invitados» y «Honorarios». Los libros existentes no cambian.
- La bienvenida es más sencilla: el idioma está en un botón pequeño, importar un respaldo es un enlace y «Saltar» queda abajo.
- Los libros nuevos ya no traen el departamento de Construcción. Sin ese fondo, pro-templo va a gastos generales. Los libros existentes no cambian.
- Los respaldos se guardan en un archivo `.tsrb`, que no se abre como texto. El cifrado y la clave son los de antes. La versión 1.0.0 no puede abrirlos; los `.json` anteriores se siguen abriendo.
- «Dejar de sugerir» pasa a «Marcar como inactivo».
- «Anciano» pasa a «Primer anciano» en las pantallas, las firmas y los informes.
- La barra bajo el balance es más baja, con margen y esquinas redondeadas.
- En Libro > Cultos, el botón queda fijo arriba y se llama «Registrar conteo».
- Los campos de zona, auditor local y auditor externo ya no llevan nota debajo.
- La clave del respaldo se puede ver mientras se escribe, y la app avisa si las dos no coinciden.

### Corregido

- Los campos de la clave ya no se enciman al proteger un respaldo.
- El aviso de firma sin nombre ya dice el cargo en inglés y francés.

## [1.0.0] - 2027-01-01

Primera versión para Android 7.0 o superior. Funciona sin internet, en teléfonos y tablets, en español, inglés y francés.

> Antes de usarla con datos reales, haga un respaldo y pruebe a restaurarlo. Al desinstalar la app se borran sus datos.

### Añadido

**Sobres y cultos**

- Un sobre por persona, con diezmo, ofrenda y los demás conceptos en el orden que usted elija.
- Reparto de cada concepto entre la iglesia y el campo.
- Directorio de aportantes con código, recibo en PDF y aviso si el número se repite.
- Conteo de billetes y monedas por culto, cuadrado con sus sobres, y depósitos parciales o completos.

**Gastos, fondos y bancos**

- Gastos con impuesto bancario, comprobantes y anulación con motivo.
- Departamentos por porcentaje o por partida, con traslados entre ellos y entre cuentas.
- Presupuesto de la junta y solicitudes de gasto con soporte y acta.
- Conciliación a mano o con el estado de cuenta en CSV, y partidas en tránsito de un año a otro.

**Cierre e informes**

- Cierre del mes guiado en cinco pasos, con remesa al campo y acuse.
- Informes en PDF con membrete, logo de la iglesia local y firmas, y vista previa antes de compartirlos.
- Análisis del año con gráficos, estado de aportes por persona y libro completo en Excel.

**Agenda**

- Tareas, ingresos y gastos programados, con avisos en el dispositivo y proyección del saldo.

**Para empezar**

- Guía de bienvenida: iglesia, firmas, reparto, departamentos y saldos iniciales.
- Modo claro u oscuro, seis letras y tamaño de la interfaz ajustable.

### Seguridad

- La app no pide permiso de internet. Los datos se guardan en el dispositivo, sin cifrar.
- Respaldos cifrados con una clave que solo usted conoce. Sin ella no se pueden abrir.
- Huella o PIN al abrir, y perfiles de Tesorería, Conteo y Revisión. Los dos son opcionales.
- Bitácora de cambios y meses cerrados, que solo se corrigen al reabrirlos con un motivo.
- Más detalles en [Seguridad](docs/SECURITY.md) y en la [política de privacidad](docs/POLICY_PRIVACY.md).

### Problemas conocidos

- Falta validar el flujo completo en un teléfono real y la importación con archivos de cada banco. Vea la lista en [docs/ROADMAP.md](docs/ROADMAP.md).
- La versión para iPhone y iPad está preparada, pero todavía no se publica.
