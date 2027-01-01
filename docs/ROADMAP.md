# Plan hacia una app sólida

Cada fase termina cuando se cumple su criterio. No se empieza la siguiente antes.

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

## Fase 1: estructura y pruebas

- [ ] Mover el código a la estructura de [ARCHITECTURE.md](ARCHITECTURE.md), sin cambiar conducta.
- [ ] Ampliar las pruebas de respaldo y cambio de año.
- [ ] Pruebas de pantalla para guardar un sobre y un egreso.
- [ ] Reglas de análisis (`flutter_lints`) y quitar APIs obsoletas (`material_ui`).
- [ ] Corregir E4, E5 y E6.

**Criterio:** `checks.yml` en verde sin advertencias.

## Fase 2: diseño

- [ ] `tema.dart` con color, tipografía y espacios de [DESIGN.md](DESIGN.md).
- [ ] D1, D2 y D3; después D4 a D9.
- [ ] Revisar con letra grande del sistema y con TalkBack.

**Criterio:** un sobre con diezmo y ofrenda se registra en menos de 30 segundos.

## Fase 3: confianza

- [ ] Registro de cambios y anulaciones (en vez de borrar sin rastro).
- [ ] Cierre de mes que impida editar meses ya informados.
- [ ] Decidir sobre `allowBackup`, cifrado del respaldo y bloqueo con huella.
- [ ] Recordatorio de respaldo con destino sugerido.

**Criterio:** la junta puede revisar qué se cambió después de cada informe.

## Fase 4: versión 1.0

- [ ] Llevar la app en paralelo con el Excel durante dos meses y comparar cada cierre.
- [ ] Guía de usuario con capturas en `images/`.
- [ ] Etiqueta `v1.0.0` y APK desde `release.yml`.

**Criterio:** dos cierres seguidos iguales al Excel, al centavo.
