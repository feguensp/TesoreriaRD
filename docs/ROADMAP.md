# Plan hacia una app sólida

El [plan de trabajo](PLAN.md) detalla 10 mejoras (M) y 10 funciones nuevas (N), con fuentes y pruebas de aceptación. Completar el criterio de cada fase antes de avanzar.

## Errores conocidos

Hallados leyendo el código. E1 a E3 están corregidos y con pruebas escritas, **pendientes de
ejecutarse** (`.\dev.ps1 test`).

| # | Gravedad | Problema | Estado |
| --- | --- | --- | --- |
| E1 | Crítica | `250,50` se guardaba como 25,050.00 | Corregido, `test/formato_test.dart` |
| E2 | Alta | Al cambiar de año, una fecha de banco podía pasar a otra partida o perderse | Corregido, `test/contabilidad_test.dart` |
| E3 | Alta | Con datos dañados no se ofrecían las copias internas | Corregido, `test/almacen_test.dart` |
| E4 | Media | Una partida del año anterior marcada por error no se puede desmarcar (`ui/conciliacion.dart`) | Pendiente |
| E5 | Media | Editar una línea de un sobre no cambia las demás y puede separar el recibo (`ui/formularios.dart`) | Pendiente |
| E6 | Media | Se puede eliminar una cuenta con saldo inicial y sin movimientos, y descuadra (`ui/ajustes.dart`) | Pendiente |

## Fase 0: que funcione

- [ ] Compilar en GitHub o Android Studio y corregir los errores.
- [ ] Pasar `flutter test`.
- [ ] Crear la clave de firma y guardarla en dos lugares.
- [x] Corregir E1, E2 y E3, cada uno con su prueba.
- [ ] Guardar `pubspec.lock` en Git.
- [ ] Probar en el teléfono: registrar, respaldar, desinstalar, instalar y restaurar.

**Criterio:** el APK firmado instala, las pruebas pasan y la restauración devuelve los mismos saldos.

## Fase 1 · Proteger los libros

- [ ] M01, M08 y M07. Confirmar escrituras, restaurar sin pérdida y detectar referencias rotas.
- [ ] M02, M03 y M04. Corregir E5, E6 y E4 respectivamente.
- [ ] M05, M06 y M10. Validar el reparto con la Asociación, conservar las reglas históricas y revisar el arrastre anual.
- [ ] Cubrir sobre y egreso con pruebas de pantalla. Ampliar pruebas de respaldo y cambio de año.
- [ ] Adoptar [la estructura propuesta](ARCHITECTURE.md) por etapas, activar flutter_lints y actualizar las API obsoletas.

**Criterio de salida** — checks.yml pasa sin advertencias. Las pruebas reproducen los fallos anteriores y verifican su corrección, incluso al migrar un respaldo v1.

## Fase 2 · Control de acceso y revisión

- [ ] M09 y N05. Proteger respaldos y separar permisos. Revisar allowBackup, bloqueo biométrico y recordatorio de copia externa.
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
