# Plan hacia una app sólida

El [plan de trabajo](PLAN.md) detalla 10 mejoras (M) y 10 funciones nuevas (N), con fuentes y pruebas de aceptación. Completar el criterio de cada fase antes de avanzar.

## Errores conocidos

E1 a E6 tienen correcciones y pruebas locales. Falta la verificación en un teléfono.

| # | Gravedad | Problema | Estado |
| --- | --- | --- | --- |
| E1 | Crítica | `250,50` se guardaba como 25,050.00 | Corregido, `test/formato_test.dart` |
| E2 | Alta | Al cambiar de año, una fecha de banco podía pasar a otra partida o perderse | Corregido, `test/contabilidad_test.dart` |
| E3 | Alta | Con datos dañados no se ofrecían las copias internas | Corregido, `test/almacen_test.dart` |
| E4 | Media | Desmarcar partidas heredadas | Corregido · M04 |
| E5 | Media | Evitar que una edición separe un recibo | Corregido en sobres con identificador · M02 |
| E6 | Media | Proteger cuentas con saldo inicial | Corregido · M03 |

## Fase 0: que funcione

- [ ] Compilar en GitHub o Android Studio y corregir los errores.
- [x] Pasar `flutter test --no-pub`.
- [ ] Crear la clave de firma y guardarla en dos lugares.
- [x] Corregir E1, E2 y E3, cada uno con su prueba.
- [x] Guardar `pubspec.lock` en Git.
- [ ] Probar en el teléfono: registrar, respaldar, desinstalar, instalar y restaurar.

**Criterio:** el APK firmado instala, las pruebas pasan y la restauración devuelve los mismos saldos.

## Fase 1 · Proteger los libros

- [x] M01. Confirmar el sobre después de escribirlo y permitir reintentos.
- [x] M02. Editar el sobre completo y avisar sobre líneas antiguas ambiguas.
- [x] M03. Bloquear la eliminación de cuentas con saldo inicial o extractos.
- [x] M04. Desmarcar partidas bancarias y conservar la corrección al repetir el arrastre.
- [x] M05. Evitar repartos negativos y probar importes de 1 a 100 centavos.
- [ ] Confirmar el criterio de redondeo y desempate de M05 con la Asociación.
- [x] M06. Conservar las reglas por operación y migrar libros v1.
- [x] M07. Validar referencias al cargar y restaurar libros y al guardar sobres.
- [x] M08. Comprobar que una restauración fallida conserva el saldo original.
- [x] M10. Mostrar las diferencias antes de reemplazar los saldos iniciales.
- [x] Probar la pantalla de edición del sobre, los respaldos y el cambio de año.
- [ ] Probar en pantalla el guardado de sobre y egreso, el PDF y la cancelación del arrastre.

Pruebas locales en [mejoras_test.dart](../test/mejoras_test.dart) y
[widget_test.dart](../test/widget_test.dart). El cierre mensual corresponde a N07.
- [ ] Adoptar [la estructura propuesta](ARCHITECTURE.md) por etapas, activar flutter_lints y actualizar las API obsoletas.

**Criterio de salida** — checks.yml pasa sin advertencias. Las pruebas reproducen los fallos anteriores y verifican su corrección, incluso al migrar un respaldo v1.

## Fase 2 · Control de acceso y revisión

- [x] M09. Cifrar exportaciones, leer v1 y probar la recuperación y el rechazo de claves incorrectas.
- [ ] Restaurar un respaldo cifrado en otro teléfono y cotejar los saldos.
- [x] N05. Separar perfiles de tesorería, conteo y revisión.
- [x] N06. Conservar originales y motivos de anulación en bitácora.
- [x] N07. Proteger el cierre mensual y conservar informes al reabrir.
- [x] Ofrecer bloqueo con huella o PIN y ocultar el contenido en recientes.
- [ ] Probar el bloqueo en un teléfono con Android 8 o anterior y en otro con Android 13 o posterior.
- [ ] Compilar para iOS y probar en un iPhone: bloqueo, avisos, compartir, fotos, respaldo y vista de recientes.
- [x] Decidir sobre allowBackup: se mantiene la copia automática de Google.

**Criterio de salida** — El revisor reconstruye una corrección después de restaurar el libro. El auxiliar no puede modificar el cierre ni exportar el padrón de aportantes.

## Fase 3 · Del sábado a la remesa

- [x] N01. Cuadrar sobres y ofrenda suelta por culto con dos responsables.
- [x] N02. Aplicar depósitos parciales al efectivo del lote.
- [x] N03. Comparar semanas y códigos y exportar el cotejo sin nombres.
- [x] N04. Vincular egresos de remesa y acuses al período de origen.
- [x] Importar el estado de cuenta en CSV y proponer coincidencias.
- [ ] Probar la importación con un archivo real de cada banco.
- [ ] Validar códigos y archivos con la Asociación y ensayar en Android.
- [x] Aplicar D1 a D3 de [DESIGN.md](DESIGN.md).
- [ ] Aplicar D4 a D9. Probar con letra grande y TalkBack.

**Criterio de salida** — Registrar un sobre de diezmo y ofrenda en menos de 30 segundos y completar el [ensayo del sábado](PLAN.md#ensayo-de-un-sábado-y-su-cierre) sin diferencias.

## Fase 4 · Piloto y versión 1.0

- [ ] Trabajar dos meses en paralelo con Excel y cotejar con el reporte que acepte la Asociación.
- [ ] Comparar caja, bancos, partidas en tránsito, remesas y fondos por departamento. Investigar cada diferencia antes de cerrar.
- [ ] Publicar la guía con capturas en images/, preparar la versión 1.0.0 con `dev.ps1 version` y subirla a main (release.yml la etiqueta y la publica).

**Criterio de salida** — Dos cierres consecutivos coinciden al centavo y tesorería comprueba la recuperación en otro teléfono.

## Fase 5 · Presupuesto y atención al aportante

- [x] N08. Comparar presupuesto, ejecución y saldo por departamento.
- [x] N09. Resolver solicitudes de efectivo con acta y soporte recuperable.
- [x] N10. Revisar y exportar estados individuales por código.
- [ ] Probar selección de soportes y entrega de PDF y CSV en un teléfono.

Cobertura local en [gestion_test.dart](../test/gestion_test.dart) y
[gestion_ui_test.dart](../test/gestion_ui_test.dart). La aceptación de campo sigue pendiente.

**Criterio de salida** — La junta puede rastrear un gasto hasta su aprobación y cada aportante recibe únicamente su propio detalle.

## Fase 6 · Agenda y movimientos programados

- [x] N11. Crear tareas únicas y periódicas, con reglas de calendario y excepciones por fecha.
- [x] N12. Configurar avisos locales de Android, permiso, horario de silencio y reinicio.
- [x] N13. Ofrecer plantillas editables de tesorería.
- [x] N14. Detectar pendientes de conciliación, remesa, depósitos, solicitudes, presupuesto, cierre y respaldo.
- [x] N15. Confirmar egresos programados con comprobante, impuesto y revisión de duplicados.
- [x] N16. Confirmar ingresos programados o vincular un registro existente.
- [x] N17. Consultar calendario, atrasos y vistas de día, semana y mes.
- [x] N18. Proyectar el saldo local sin incluir operaciones previstas en la contabilidad.
- [x] N19. Conservar asignaciones, evidencias, motivos e historial por fecha en los respaldos.
- [x] N20. Mostrar un resumen en el tablero y configurar avisos privados.
- [ ] Probar permisos concedidos y denegados en Android, app cerrada, reinicio, cambio de zona horaria y restauración en otro equipo.
- [ ] Verificar los plazos reales con tesorería y la junta.

Pruebas locales en [agenda_test.dart](../test/agenda_test.dart). El cierre de fase requiere
comprobar la entrega en Android y cotejar una operación manual con otra programada sin duplicarlas.

## Fase 7 · Versión 1.1.0

Detalle, decisiones y pruebas de aceptación en el [plan de la 1.1.0](PLAN_1.1.md).

- [x] Entrega 1. Correcciones y cambios rápidos.
- [x] Entrega 2. Bienvenida.
- [x] Entrega 3. Reglas del libro: destinos, cuentas y categorías.
- [x] Entrega 4. Sobres y aportantes.
- [x] Entrega 5. Perfiles, PIN y bloqueo.
- [x] Entrega 6. Configuración, perfil de la iglesia y Acerca de.
- [x] Entrega 7. Estado de los aportantes y archivo de respaldo.

**Criterio de salida** — Un respaldo de la 1.0.0 se restaura en la 1.1.0 con los mismos saldos y las pruebas de cada entrega pasan.
