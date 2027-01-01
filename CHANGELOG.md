# Registro de cambios

Formato basado en [Keep a Changelog](https://keepachangelog.com/es-ES/1.1.0/).
Versiones según [SemVer](https://semver.org/lang/es/).

## [Sin publicar]

### Añadido

- Preparación para iPhone y iPad: proyecto, icono, permisos, avisos, Face ID, fotos y teclado. Todavía no se ha probado en un equipo ni se publica.
- El teléfono se escribe con el teclado de marcar. La zona, el intervalo y el número de cheque, con el de números.
- El sobre nuevo trae puestos solo Diezmo y Ofrenda. El orden de los demás conceptos se cambia en **Iglesia > Reglas del libro > Conceptos de ingreso**.
- Guía de bienvenida al instalar: iglesia, firmas, reparto, departamentos y saldos. Se puede saltar o importar un respaldo.
- En la guía se agregan, cambian o quitan cuentas y departamentos. Banreservas y la Asociación Fiduciaria Dominicana de los Adventistas se agregan con un toque, también en **Iglesia > Reglas del libro > Cuentas**.
- Un libro nuevo trae un solo banco, Banco Popular, separa Mayordomía de Tesorería y suma Educación y Salud y Temperancia. Los libros existentes no cambian.
- Las cuentas, los departamentos, los conceptos y las categorías que usted agrega o cambia se muestran siempre como los escribió, en cualquier idioma.
- El primer libro es el del año en curso.
- Política de privacidad y documento de seguridad.
- Publicación automática: al subir una versión a `main` se crean la etiqueta y la publicación, con su APK y sus cambios.
- Animaciones suaves al cambiar de página, vista, mes o tema. Se desactivan en **Iglesia > Aplicación > Animaciones**.
- `app.json` reúne el nombre, el paquete, la versión y los demás datos de la app.
- Comprobaciones de traducciones en GitHub: textos en español, saltos de línea, espacios y textos sin traducir.
- La app empieza sin datos de ninguna iglesia, e Inicio avisa de completarlos.
- Barra de dos colores más baja en Inicio y con las esquinas del corte redondeadas.
- Diseño para tablets de hasta 12 pulgadas: barra lateral, dos columnas y listas centradas.
- Tamaño de la interfaz ajustable entre 80% y 160% en **Iglesia > Aplicación > Tamaño**. El máximo depende de la pantalla.
- App en español, inglés y francés, con los PDF, el Excel y los avisos. El español es el idioma inicial; se cambia en **Iglesia > Aplicación > Idioma**.
- Rediseño completo: cuatro páginas (Inicio, Libro, Informes, Iglesia) y un botón central para registrar. Sustituye al Tablero, a Registros y al menú **Más**.
- Perfil de la iglesia con nombre, distrito, zona, campo, dirección, teléfono, logo y responsables.
- Informes con membrete y logo de la iglesia local. Firman tesorero y anciano; Mayordomía y diácono son opcionales.
- Vista previa de cada informe antes de compartirlo o guardarlo.
- Cierre del mes guiado en cinco pasos.
- Análisis del año con gráficos de resumen, ingresos y gastos.
- Cerrar sesión y eliminar todos los datos, con confirmación escrita.
- Seis letras para elegir. La de fábrica pasa a ser Archivo.
- Libro v6, con el perfil y el logo. Lee de v1 a v5; las versiones anteriores de la app no abren respaldos v6.
- Tipografía Inter en la app y en los PDF, con cifras del mismo ancho. Los PDF ya no cambian por `?` los caracteres fuera de Latin-1.
- Iconos Hugeicons Stroke Rounded en todas las pantallas.
- Sugerencias con todos los nombres de aportantes ya escritos, tengan código o no, y también en Beneficiario.
- Los formularios piden confirmación antes de salir con cambios sin guardar.
- Tablero con la barra de cuadre y los pendientes al inicio. Las tarjetas y los gráficos pasan a **Ver análisis**.
- Registros con los filtros en un panel. Cada pestaña ofrece solo los que tienen efecto en ella.
- Nuevo sobre con concepto y monto en una fila, y el total siempre visible, también con el teclado abierto.
- Menú **Más** agrupado en Operación, Control y Configuración.
- Directorio de aportantes con sugerencias al escribir el nombre y código automático.
- Importación del estado de cuenta en CSV, con propuestas de conciliación que se confirman a mano.
- Aviso al guardar un recibo repetido o una «Ofrenda designada» sin departamento. También salen en Alertas.
- Bloqueo opcional con la huella o el PIN del teléfono.
- Libro v5: los soportes e informes se guardan como archivos aparte. El respaldo los sigue incluyendo.
  Las versiones anteriores de la app no abren respaldos v5.
- Ajustes de apariencia con modo del sistema, claro u oscuro. La selección se conserva en el dispositivo.
- N11–N14. Agenda con fechas únicas o recurrentes, plantillas, alertas contables y avisos locales opcionales de Android.
- N15–N18. Programación de ingresos y egresos, confirmación o vínculo manual, calendario y proyección de caja.
- N19–N20. Responsables, notas, soportes, historial, resumen en el tablero y preferencias de notificaciones.
- Libro v4 con lectura de v1 a v3. La exportación cifrada mantiene su formato externo.

- N01 y N02. Lotes por culto, dos responsables, cuadre por medio de pago y depósitos parciales.
- N03 y N04. Cotejo de siete días con CSV sin aportantes, aplicación de pagos de remesa y acuses.
- N05 a N07. Perfiles locales opcionales, bitácora, anulaciones con motivo, cierres y reaperturas con PDF histórico.
- N08 y N09. Presupuesto de junta y solicitudes con soporte, acta y pago único en efectivo.
- N10. Estados individuales en PDF por código y meses con revisión del destinatario.
- Libro v3 con lectura de formatos anteriores. Los perfiles y adjuntos viajan en el respaldo.

- M02 y M06. Los sobres nuevos tienen identidad propia. El libro v2 conserva el reparto y la
  tasa aplicada. Al importar v1 se usan las reglas disponibles en ese libro y se avisa si
  coinciden varias líneas antiguas.
- M09. Los respaldos externos se cifran con clave. Se pueden importar copias v1 sin cifrar.
- M10. Vista previa de cambios en cuentas, departamentos, remesa y tránsito antes de actualizar saldos.

- Registro de ingresos, egresos y traslados entre departamentos y cuentas.
- Tablero, departamentos, conciliación, remesas, conteo del sábado y apertura de año.
- Informes PDF, recibos, exportación a Excel, respaldo y restauración.
- Pruebas de las reglas contables con datos de ejemplo.
- Flujo de GitHub Actions para el APK.
- Documentación de arquitectura, diseño y plan.

- Nombre de la app: Tesorería RD (paquete `com.tesoreriard.tesoreria_rd`). Los respaldos hechos con el nombre anterior, Tesorería ACD, se siguen abriendo.
- Icono y mockups en `images/`.
- Script `dev.ps1` con las tareas de desarrollo.

### Seguridad

- La sesión de un perfil se cierra tras una hora con la app en segundo plano.
- La vista de apps recientes no muestra el contenido. Antes de Android 13 esto también impide las capturas.
- Los informes y respaldos compartidos ya no quedan en la caché del teléfono.
- Se rechazan los respaldos con registros de agenda, presupuesto o cierre malformados.
- La clave de firma solo llega al paso de GitHub que la usa. Las acciones se fijan por commit.

### Corregido

- Los avisos ya no tapan el botón de guardar y el nuevo sustituye al anterior.
- Algunos porcentajes enteros salían con decimales, como 57.00%.
- Dos toques seguidos en Guardar registraban el movimiento dos veces.
- Si falla el guardado, el formulario sigue abierto y explica la causa.
- Un porcentaje ilegible se guardaba como 0 %. Ahora se rechaza.
- El APK de GitHub usaba otro identificador de paquete y no actualizaba la app instalada desde el PC.

- M01 y M08. Una escritura fallida permite reintentar el sobre sin duplicarlo ni ofrecer
  el recibo. Restaurar un archivo conserva el libro anterior hasta completar la escritura.
- M03 y M04. Se protege la cuenta con saldo inicial o extractos y se puede desmarcar una
  partida heredada sin duplicarla al repetir el arrastre.
- M05. Si el redondeo supera el ingreso, se descuenta el exceso del destino que más se
  redondeó hacia arriba. En empate se ajusta el último en el orden campo, mundial y radio.
- M07. Se rechazan libros con referencias contables inválidas antes de activarlos.

- Los montos con coma decimal se multiplicaban por 100. Lo dudoso ahora se rechaza con un aviso.
- Al cambiar de año, las fechas de banco ya no pasan a otra partida ni se pierden.
- Si los datos se dañan, se pueden recuperar las copias internas.

### Problemas conocidos

- Ver la lista en [docs/ROADMAP.md](docs/ROADMAP.md).
