# Plan de la versión 1.1.0

Mejoras pedidas tras usar la 1.0.0. Cada tarea indica qué cambia, en qué archivo y cómo se comprueba. Las rutas parten de `lib/`. El estado general está en el [roadmap](ROADMAP.md).

## Decisiones pendientes

Si no se dice otra cosa, se aplica la propuesta.

| # | Pregunta | Propuesta |
| --- | --- | --- |
| D1 | ¿Qué puede hacer cada rol? | **Decidido:** la [tabla de permisos](#permisos-por-rol): los seis ven toda la información; solo Tesorero y Asistente registran |
| D2 | ¿Qué pasa si se olvida el PIN? | **Decidido:** el tesorero pone uno nuevo a los demás. Si lo olvida el único tesorero, se restablece con el bloqueo del dispositivo y queda en la bitácora |
| D3 | ¿A dónde va el Fondo de Inversión? | **Decidido:** se queda en la iglesia local y va a gastos generales. Solo en libros nuevos |
| D4 | ¿A dónde va «Pro-templo» sin el departamento de Construcción? | **Decidido:** a un fondo temporal de Construcción, que se abre solo cuando la iglesia está construyendo. Si no existe, a gastos generales |
| D5 | ¿«Ofrenda de acción social» pasa de Diáconos a Dorcas? | **Decidido.** Sí, solo en libros nuevos |
| D6 | ¿Qué pasa con Radio Amanecer en otros campos? | **Decidido:** se muestra siempre, con 3 % en la Asociación Central Dominicana y 0 % en los demás. Ahí se queda el 60 % en la iglesia |
| D7 | ¿Quiénes figuran como colaboradores? | **Decidido.** Solo el desarrollador. Si hay nombres más adelante, se añade la fila |

## Reglas para todas las tareas

- Los libros y respaldos de la 1.0.0 se abren sin perder datos ni cambiar saldos. El formato pasa de 6 a 7; la 1.0.0 rechazará los respaldos nuevos con su aviso actual.
- Los valores de fábrica nuevos solo afectan a libros nuevos.
- Todo texto nuevo va en español, inglés y francés, y cabe en el ancho mínimo y con letra grande.
- Cada entrega termina con `flutter analyze` y `flutter test` sin errores y su línea en `CHANGELOG.md`.

## Entrega 1 · Correcciones y cambios rápidos (hecha)

| ID | Cambio | Dónde | Se acepta cuando |
| --- | --- | --- | --- |
| A1 | **Error:** los dos campos de clave se enciman al proteger el respaldo. Están pegados y usan etiqueta flotante. Pasar a `Etiquetado`, con botón para ver la clave y aviso si no coinciden | `ui/respaldo.dart`, `_clave` | No se tocan con letra al 160 % ni con el teclado abierto |
| A2 | Barra bajo el balance: 32 px de alto (hoy 44), margen de 20 px a los lados y solo las esquinas exteriores redondeadas. Igual cuando no hay datos | `ui/inicio.dart`, `BarraCuadre` | Se ve igual con 0 %, 50 % y 100 % |
| A3 | Cultos: el botón queda fijo sobre la lista y se llama «Registrar conteo», como en el perfil de Conteo | `ui/cultos.dart` | Con 30 cultos se llega al botón sin desplazarse |
| A4 | Quitar las notas bajo auditor local, auditor externo y zona. La zona se sigue validando al guardar | `ui/iglesia.dart`, `ui/bienvenida.dart` | Una zona 100 sigue dando aviso |
| A5 | «Anciano» pasa a «Primer anciano» en pantallas, firmas y PDF. El dato guardado conserva su nombre interno | `ui/`, `pdf.dart` | Un libro de la 1.0.0 muestra a la misma persona |

## Entrega 2 · Bienvenida (hecha)

| ID | Cambio | Se acepta cuando |
| --- | --- | --- |
| B1 | Idioma en un botón pequeño arriba a la derecha: icono de globo y «ES», «EN» o «FR». Se prefiere a la bandera porque un idioma se habla en varios países | Se cambia en dos toques y TalkBack dice el idioma |
| B2 | Descripción más pequeña bajo el nombre. «Importar un respaldo» pasa a enlace discreto. «Saltar» va abajo y centrado, también en los cinco pasos | «Configurar mi iglesia» es el único botón destacado |
| B3 | Paso 1: nota pequeña «Otros aspectos del perfil se pueden agregar luego en Iglesia > Editar», que es donde están | La ruta existe |
| B4 | Campo: lista con los [seis campos](#campos-conocidos) y «Otro», que abre un texto libre. Igual en el perfil de la iglesia. Ninguno viene elegido | Un campo escrito a mano en la 1.0.0 aparece como «Otro», sin cambiar |
| B5 | Paso 3: Radio Amanecer siempre visible, con 3 % en la Asociación Central Dominicana y 0 % en los demás campos. «Agregar otro destino» permite nombre y porcentaje. Ver C1 | Cambiar de campo ajusta el porcentaje, salvo que la persona ya escribiera otro |
| B6 | Paso 4: agregar Dorcas (ayuda social) sin porcentaje y quitar Construcción. Su 5 % pasa a gastos generales | Un libro existente conserva Construcción, sus saldos y su traducción |

### Campos conocidos

1. Asociación Central Dominicana (ACD)
2. Asociación Dominicana del Norte (ADN)
3. Asociación Dominicana del Este (ADE)
4. Asociación Dominicana del Sur (ADS)
5. Asociación Dominicana del Sureste (ADOSE)
6. Asociación Dominicana del Nordeste (ADNE)

La sigla ayuda a elegir. En el membrete sale el nombre completo. Confirmar las siglas antes de publicar.

## Entrega 3 · Reglas del libro

| ID | Cambio | Dónde | Se acepta cuando |
| --- | --- | --- | --- |
| C1 | **Hecha.** Destinos adicionales de la ofrenda, con nombre y porcentaje, junto al campo, Misión Mundial y Radio Amanecer | `modelos.dart`, `contabilidad.dart`, `pdf.dart`, `excel.dart`, cierre | Con dos destinos, reparto, remesa, PDF y Excel cuadran de 1 a 100 centavos. Los ingresos antiguos no cambian |
| C2 | **Hecha.** Al cambiar de campo en el perfil, la app propone el porcentaje de la radio. Solo afecta a ingresos nuevos | `ui/iglesia.dart` | Los meses anteriores conservan sus importes |
| C3 | **Hecha.** Tipos de cuenta: Efectivo, Cuenta de ahorro, Cuenta corriente y Cuenta de inversión. Las tres últimas funcionan como banco: depósitos, conciliación e impuesto | `modelos.dart`, `esBanco` | Una cuenta «Banco» de la 1.0.0 sigue conciliando y pide elegir su tipo, sin suponerlo |
| C4 | **Hecha.** Icono y color por categoría de gasto, de una paleta fija legible en claro y oscuro. Los gráficos usan esos colores. Los conceptos de ingreso también llevan color | `modelos.dart`, `ui/ajustes.dart`, `ui/analisis.dart` | Cada gráfico lleva nombre además de color |
| C5 | **Hecha.** Permitir cambiar icono, color y tipo de banco con meses cerrados. Antes el cierre comparaba cuentas y categorías completas y lo impedía | `gestion.dart`, `hastaMes` | Cambiar un color no pide reabrir; cambiar un saldo sí |

## Entrega 4 · Sobres y aportantes

| ID | Cambio | Se acepta cuando |
| --- | --- | --- |
| S1 | **Hecha.** Al guardar un sobre nuevo no se pregunta si compartir. Un aviso confirma «Sobre S-0012 guardado», con la opción «Compartir recibo», y el formulario queda vacío. Se conservan fecha, cuenta y método, y avanza el número. Al editar, se cierra como ahora | Se registran cinco sobres seguidos sin diálogos. Salir con el formulario vacío no pregunta nada |
| S2 | **Hecha.** Si el concepto ya tiene destino, solo se pide el monto: gratitud, ofrenda especial, decimotercer sábado, recolección, pro-templo, acción social, intereses y excedente. También el Fondo de Inversión (D3) | El departamento solo aparece en conceptos sin destino. Un sobre antiguo conserva el suyo al editarlo |
| S3 | **Hecha.** Identificadores distintos a la vista: `A001` para aportantes y `S-0001` para sobres. El número de recibo guardado no cambia | No se confunden en listas, búsqueda ni PDF |
| S4 | **Hecha.** Nombre y apellido separados, y fecha de registro. La fecha sale del primer registro o, si no hay, del primer sobre. Los nombres existentes no se parten solos: una lista «Revisar apellidos» propone la división | Ningún nombre cambia sin confirmarlo |
| S5 | **Hecha.** Directorio: ordenar por nombre, apellido, código o fecha. Filtrar por activos, sin apellido y fecha de registro | El orden elegido se conserva |
| S6 | **Hecha.** Registrar desde el sobre. Ya existe («Agregar al directorio»); se ajusta a nombre y apellido | No se pierde lo escrito en el sobre |
| S7 | **Hecha.** Agregar varios: pegar una lista o importar `.txt`, `.csv` o `.xlsx`. Vista previa con repetidos marcados antes de guardar. Un `.xls` antiguo se reconoce y se pide guardarlo como `.xlsx` | 200 nombres se guardan en una sola operación; cancelar no deja ninguno |
| S8 | **Hecha.** El tesorero y el primer anciano entran solos al directorio al guardar sus nombres. Si ya están, no se duplican. Si cambia el cargo, la persona anterior permanece | Guardar dos veces no crea repetidos |
| S9 | **Hecha.** Pantalla del aportante: al tocarlo se ven sus sobres y el total, con filtros por año, meses y concepto, sin generar un informe. Desde ahí se abre el sobre, se edita la persona o se prepara el estado | El total coincide con el del PDF para el mismo período |
| S10 | **Hecha.** Estado de aportes: título, descripción y un botón. La persona se elige con buscador, no en un menú largo | Se encuentra a alguien entre 300 |
| S11 | **Hecha.** Verificación del destinatario: nombre y código grandes, período, cantidad de sobres, total y detalle plegado. Botón «Es para {nombre}» | Se reconoce a la persona sin leer el detalle |

## Entrega 5 · Perfiles, PIN y bloqueo

Hoy solo aparece un rol porque el primer perfil debe ser de Tesorería; Conteo y Revisión salen después. Se mostrarán todos desde el principio, con la explicación al lado.

### Permisos por rol

| Acción | Tesorero | Asistente | Anciano, Mayordomía, Pastor, Auditor |
| --- | --- | --- | --- |
| Ver saldos, movimientos, aportes e informes | Sí | Sí | Sí |
| Exportar informes | Sí | Sí | Sí, queda en la bitácora |
| Registrar y editar sobres, gastos, conteos y agenda | Sí | Sí | No |
| Anular, cerrar o reabrir meses | Sí | No | No |
| Reglas del libro y datos de la iglesia | Sí | No | No |
| Perfiles, respaldo, restauración y eliminar datos | Sí | No | No |

Los perfiles actuales de Conteo y Revisión siguen con su acceso limitado. No se convierten solos, porque Revisión hoy no ve aportes por persona.

| ID | Cambio | Se acepta cuando |
| --- | --- | --- |
| P1 | **Hecha.** Permisos por acción en un solo lugar, comprobados al guardar y no solo en los botones. Modo de solo consulta para las pantallas principales | Una prueba por rol intenta cada acción prohibida y se rechaza |
| P2 | **Hecha.** PIN de 4 dígitos con teclado numérico. Las claves de la 1.0.0 siguen entrando hasta cambiarlas. La clave del **respaldo** sigue siendo de 12 caracteres, porque ese archivo sale del dispositivo | Un perfil antiguo entra con su clave y puede pasar a PIN |
| P3 | **Hecha.** Límite de intentos: tras 5 fallos espera 30 segundos, y cada fallo siguiente duplica la espera hasta 15 minutos. Se mantiene al reiniciar. Cuatro dígitos son solo 10 000 combinaciones | Cerrar la app no reinicia la espera |
| P4 | **Hecha.** Editar nombre, rol y PIN, o eliminar un perfil. No se puede quitar al último tesorero. La bitácora conserva el nombre y las tareas asignadas siguen a la persona | Al renombrar no se pierde ninguna tarea |
| P5 | **Hecha.** Tiempo para volver a pedir acceso: al salir, 1, 5, 15 o 30 minutos, 1 o 4 horas. Dos ajustes rápidos: «Dispositivo personal» (1 hora) y «Dispositivo compartido» (1 minuto). De fábrica, 30 minutos. El mismo tiempo vale para la huella y el perfil, que hoy usan 5 minutos y 1 hora | La app siempre pide acceso si el sistema la cerró |

## Entrega 6 · Configuración, perfil de la iglesia y Acerca de

| ID | Cambio | Se acepta cuando |
| --- | --- | --- |
| G1 | **Hecha.** Configuración en filas con su valor actual: Idioma, Tema, Tamaño, Letra, Animaciones, Seguridad y Avisos. Cada una abre sus opciones en un panel | Cabe casi entera en un teléfono, sin botones de radio a la vista |
| G2 | **Hecha.** Hora del aviso de pendientes, hoy fija a las 8:00. Si cae en el horario de silencio, la pantalla indica cuándo llegará | El aviso se programa a la hora elegida |
| G3 | **Hecha.** Recorte del logo: mover, acercar y ver el círculo antes de aceptar. Se hace en la app, sin otra dependencia. El recorte nunca baja de 400 px. Se quita el comentario de que no era cuadrada | En el perfil se ve circular; los PDF mantienen la imagen cuadrada |
| G4 | **Hecha.** Acerca de: versión, desarrollador, colaboradores, copyright y «Powered by Flutter». Luego tres enlaces: Privacidad, Seguridad y Reportar un error. Al final, las licencias en lista compacta con su cantidad | Los enlaces abren el navegador. La app sigue sin permiso de internet |

G4 necesita `url_launcher` y que `tool/app.dart` copie el desarrollador y el repositorio a `datos_app.dart`. La política de privacidad ya explica que esos enlaces salen de la app.

## Entrega 7 · Aportantes y archivo de respaldo

| ID | Cambio | Se acepta cuando |
| --- | --- | --- |
| H1 | **Hecha.** Cada aportante es miembro o visita, y activo o inactivo. De fábrica, miembro activo, también los que ya estaban. Se elige en la ficha, en el sobre y para toda una lista | Un inactivo no se sugiere, pero su nombre completo lleva su código. Sus sobres no cambian |
| H2 | **Hecha.** Respaldos en un archivo binario `.tsrb`, con el mismo cifrado | No se abre como texto. Cambiar un byte lo invalida. Los `.json` de antes, con clave o sin ella, se siguen abriendo |

## Orden y publicación

1. Entregas 1 y 2: son independientes y se notan de inmediato. B5 necesita C1, así que ambas van juntas.
2. Entrega 3, antes de la 4: S2 depende de los destinos definitivos.
3. Entrega 5 aparte y con más pruebas: cambia quién puede ver y modificar los datos.
4. Entrega 6, y después probar en un teléfono: restaurar un respaldo real de la 1.0.0 y cotejar saldos.
5. **Hecho.** Actualizar `user_guide/`, `SECURITY.md` y `POLICY_PRIVACY.md` (PIN, roles, tiempos y enlaces).
6. Ejecutar `dart tool/app.dart version 1.1.0`. Crea la sección del changelog; al subirla a main se publica.

El número ya es 1.1.0 (compilación 2), pero sin esa sección GitHub no publica nada.
