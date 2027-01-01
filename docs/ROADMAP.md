# Plan hacia una app sólida

Cada fase termina cuando se cumple su criterio. No se empieza la siguiente antes.

## Errores conocidos

Hallados leyendo el código; ninguno se ha reproducido en un teléfono.

| # | Gravedad | Problema | Dónde |
| --- | --- | --- | --- |
| E1 | **Crítica** | `250,50` se guarda como 25,050.00: la coma se borra como si fuera de miles | `formato.dart`, `leerMonto` |
| E2 | Alta | Al actualizar saldos del año siguiente, una fecha de banco ya marcada puede pasar a otra partida (se identifican por posición) | `contabilidad.dart`, `trasladarSaldos` |
| E3 | Alta | Si el archivo de datos se daña, la pantalla de recuperación no ofrece el `.bak` ni las copias diarias | `almacen.dart`, `ui/respaldo.dart` |
| E4 | Media | Una partida en tránsito marcada por error no se puede desmarcar si viene del año anterior | `ui/conciliacion.dart` |
| E5 | Media | Editar una línea de un sobre no cambia las demás y puede separar el recibo | `ui/formularios.dart` |
| E6 | Media | Se puede eliminar una cuenta sin movimientos pero con saldo inicial, y descuadra | `ui/ajustes.dart`, `_enUso` |

## Fase 0: que funcione

- [ ] Compilar en GitHub o Android Studio y corregir los errores.
- [ ] Pasar `flutter test`.
- [ ] Crear la clave de firma y guardarla en dos lugares.
- [ ] Corregir E1, E2 y E3, cada uno con su prueba.
- [ ] Guardar `pubspec.lock` en Git.
- [ ] Probar en el teléfono: registrar, respaldar, desinstalar, instalar y restaurar.

**Criterio:** el APK firmado instala, las pruebas pasan y la restauración devuelve los mismos saldos.

## Fase 1: estructura y pruebas

- [ ] Mover el código a la estructura de [ARCHITECTURE.md](ARCHITECTURE.md), sin cambiar conducta.
- [ ] Pruebas de `leerMonto`, respaldo, archivo dañado, cambio de año y partidas.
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
