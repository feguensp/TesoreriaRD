# Pautas de diseño

La apariencia se elige en **Más → Ajustes**. Los temas claro y oscuro usan Material 3 y los colores de estado de `lib/tema.dart`. También están aplicados la barra de cuadre, el orden del Tablero, el panel de filtros de Registros y el formulario de sobre (D1 a D3). Las demás pautas siguen como propuesta.

## 1. Para quién y para qué

- **Usuario:** el tesorero de la iglesia, en un solo teléfono y sin internet.
- **Momentos de uso:** contar sobres el sábado, registrar un gasto con la factura en la mano,
  conciliar a fin de mes y presentar el informe a la junta.
- **Pregunta que la app debe responder primero:** ¿cuánto dinero hay, de quién es y cuadra?

## 2. Principios

1. **De quién es el dinero.** El color distingue lo que se remite al campo de lo que es de la
   iglesia. No se usa color solo para decorar.
2. **El cuadre está siempre a la vista.** `Dinero = Por remitir + Fondos locales`.
3. **Las cifras mandan.** Montos alineados a la derecha, con dígitos de igual ancho.
4. **Registrar rápido.** Un sobre se anota sin salir de una sola pantalla.
5. **Nada se pierde en silencio.** Avisar antes de descartar, borrar o sobrescribir.

## 3. Color

| Nombre | Hex | Uso |
| --- | --- | --- |
| Tinta | `#1B2A41` | Texto, barra superior, acción principal |
| Fondo | `#F6F8F7` | Fondo de pantalla |
| Superficie | `#FFFFFF` | Listas, formularios y hojas |
| Local | `#1F6F5C` | Fondos de la iglesia, ingresos, "CUADRADO" |
| Campo | `#8A5A00` | Por remitir a la Asociación/Misión, avisos |
| Alerta | `#A32D2D` | Sobregiros, errores, "DESCUADRADO" |
| Apoyo | `#5A6676` | Texto secundario |

Todos los colores de texto superan 5:1 sobre `Fondo` y `Superficie` (WCAG AA pide 4.5:1).
Un estado nunca se comunica solo con color: lleva palabra o icono.
En modo oscuro, los ingresos usan `#89DCC0` y los avisos usan `#FFCF76`. Sus fondos de estado son `#123D34` y `#483510`. Los errores usan los colores de error de Material. El modo Sistema sigue la apariencia de la plataforma en tiempo real.

## 4. Tipografía

Una sola familia: **Inter 4.1** (licencia OFL), incluida en `assets/fonts/`. Se usa en la app
(`lib/tema.dart`) y en los PDF (`lib/pdf.dart`). Se eligió frente a DM Sans porque tiene cifras
tabulares, necesarias para alinear montos.

Los iconos son **Hugeicons 4.5 Stroke Rounded** (licencia MIT). Están en `lib/ui/iconos.dart`;
no use `Icons` de Material.

| Estilo | Tamaño / peso | Uso |
| --- | --- | --- |
| Cifra principal | 32 / 600 | Dinero en caja y bancos |
| Título | 20 / 600 | Título de pantalla y de sección |
| Cuerpo | 16 / 400 | Listas y formularios |
| Apoyo | 13 / 400 | Fechas, cuentas, notas |

Montos con `FontFeature.tabularFigures()`. Respetar el tamaño de letra del sistema.

## 5. Espacio y forma

- Escala: 4, 8, 12, 16, 24, 32.
- Margen de pantalla 16. Texto alineado a la izquierda, montos a la derecha.
- Radio 8 en campos y botones, 12 en hojas.
- Listas con separadores. Tarjeta solo para un grupo que se lee como unidad.
- Área táctil mínima de 48 × 48.

## 6. Elemento distintivo: la barra de cuadre

Una barra dividida en proporción, al inicio del Tablero. Es la identidad contable hecha visible.

```
Dinero en caja y bancos
RD$ 427,753.00                          Cuadrado ✓
[■■■■■■■■■■■■■■■■■■■■■■■■■|░░░░░░░░░░░░░░░░░░]
 Fondos de la iglesia       Por remitir
 RD$ 241,980.00             RD$ 185,773.00
```

(Cifras de los datos de ejemplo.) Si descuadra, aparece un tramo en `Alerta` con la diferencia y
el enlace a la causa probable (saldos iniciales).

## 7. Pantallas objetivo

**Tablero**: barra de cuadre, después "Pendiente de hacer" (respaldo, conciliación, sobregiros),
luego el mes. Estadísticas y gráficos van a "Ver análisis".

```
[Enero 2027 ▾]
[ barra de cuadre ]
Pendiente de hacer
  ! Hacer respaldo                           >
Este mes
  Ingresos                         RD$ 0.00
  Egresos                          RD$ 0.00
Ver análisis                                 >
[Tablero] [Registros] [Deptos] [Informes] [Más]
```

**Registros**: búsqueda y un botón "Filtrar" que abre una hoja; la lista agrupada por fecha.

```
Registros                 [Enero ▾]
Ingresos | Egresos | Traslados
[ Buscar              ] [Filtrar]
sábado 2 de enero              9,100.00
  Diezmo · Juan Pérez          5,600.00
                                    (+ Nuevo sobre)
```

**Nuevo sobre**: concepto y monto en una fila; total fijo abajo junto a "Guardar sobre".

```
Sobre 0001   sábado 2 ene
Aportante [______________]
Diezmo   ▾        [  5,600.00]
Ofrenda  ▾        [    700.00]
+ Concepto
Caja General · Efectivo            cambiar
Total RD$ 6,300.00        [Guardar sobre]
```

## 8. Texto en pantalla

- Español, frases cortas, sin tecnicismos.
- El botón dice lo que hace: "Guardar sobre", "Crear respaldo", "Restaurar".
- El aviso repite el verbo: "Sobre guardado".
- Errores: qué pasó y cómo resolverlo. "Escriba el monto. Ejemplo: 1,250.50".
- Listas vacías invitan a actuar: "Sin ingresos en enero. Toque + para anotar un sobre".

## 9. Auditoría de la interfaz actual

Hecha leyendo el código. La app no se ha visto en un teléfono, así que lo que depende del tamaño
de pantalla debe confirmarse.

| # | Prioridad | Hallazgo | Dónde | Cambio |
| --- | --- | --- | --- | --- |
| D1 | Hecho | 14 tarjetas con el mismo peso; no se ve qué importa | `ui/tablero.dart` | Barra de cuadre y resumen; lo demás en "Análisis" |
| D2 | Hecho | Búsqueda y 3 filtros fijos dejan poco espacio; con teclado puede desbordarse | `ui/movimientos.dart` | Filtros en una hoja |
| D3 | Hecho | Salir de un formulario descarta lo escrito sin avisar | `ui/formularios.dart` | `PopScope` con confirmación |
| D4 | Media | Título y selector de mes compiten; el título puede cortarse | Tablero, Deptos. | Mes en una fila propia |
| D5 | Media | 9 botones de icono y solo 1 con descripción | `ui/` | `tooltip` en todos |
| D6 | Media | Listas vacías en blanco | Registros, Conteo | Texto que indique qué hacer |
| D7 | Media | El monto no se formatea al escribir; el aviso de formato dudoso sale al guardar | `ui/comunes.dart` | Validación bajo el campo |
| D8 | Media | Colores sueltos (verde, ámbar, rojo) repartidos en pantallas | `ui/` | Un solo `tema.dart` |
| D9 | Baja | El conteo pide 12 campos en columna | `ui/conteo.dart` | Tabla denominación, cantidad, importe |

## 10. Revisión contra lo genérico

Se descartaron: fondo crema con acento terracota, fondo negro con verde brillante, y el tablero de
tarjetas idénticas (que es lo que hay hoy). La decisión propia de esta app es que color y barra
representan la regla contable de la tesorería: fondos locales frente a dinero del campo.
