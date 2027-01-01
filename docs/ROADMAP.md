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
- [ ] N05. Separar permisos. Revisar allowBackup, bloqueo biométrico y recordatorio de copia externa.
- [ ] N06 y N07. Registrar anulaciones, cerrar el mes y documentar reaperturas.

**Criterio de salida** — El revisor reconstruye una corrección después de restaurar el libro. El auxiliar no puede modificar el cierre ni exportar el padrón de aportantes.

## Fase 3 · Del sábado a la remesa

- [ ] N01 y N02. Cuadrar cada culto y seguir el efectivo hasta el depósito.
- [ ] N03 y N04. Cotejar el reporte semanal y controlar pagos parciales y acuses de remesa.
- [ ] Aplicar [DESIGN.md](DESIGN.md) en tema.dart, primero D1 a D3 y luego D4 a D9. Probar con letra grande y TalkBack.

**Criterio de salida** — Registrar un sobre de diezmo y ofrenda en menos de 30 segundos y completar el [ensayo del sábado](PLAN.md#ensayo-de-un-sábado-y-su-cierre) sin diferencias.

## Fase 4 · Piloto y versión 1.0

- [ ] Trabajar dos meses en paralelo con Excel y cotejar con el reporte que acepte la Asociación.
- [ ] Comparar caja, bancos, partidas en tránsito, remesas y fondos por departamento. Investigar cada diferencia antes de cerrar.
- [ ] Publicar la guía con capturas en images/, etiquetar v1.0.0 y generar el APK con release.yml.

**Criterio de salida** — Dos cierres consecutivos coinciden al centavo y tesorería comprueba la recuperación en otro teléfono.

## Fase 5 · Presupuesto y atención al aportante

- [ ] N08 y N09. Vincular presupuesto, solicitudes, actas y comprobantes.
- [ ] N10. Generar estados individuales con revisión del destinatario.

**Criterio de salida** — La junta puede rastrear un gasto hasta su aprobación y cada aportante recibe únicamente su propio detalle.
