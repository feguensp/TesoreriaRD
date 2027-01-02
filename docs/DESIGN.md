# Pautas de diseño

Describe el rediseño de enero de 2027, ya aplicado en la app y en los informes. Los valores viven en
`lib/tema.dart` y las piezas en `lib/ui/piezas.dart`.

## 1. Para quién y para qué

- **Usuario:** el tesorero de la iglesia, en un solo teléfono y sin internet.
- **Momentos de uso:** contar sobres el sábado, registrar un gasto con la factura en la mano,
  conciliar a fin de mes y presentar el informe a la junta.
- **Pregunta que la app debe responder primero:** ¿cuánto dinero hay, de quién es y cuadra?

## 2. Principios

1. **De quién es el dinero.** El color distingue lo que se remite al campo de lo que es de la
   iglesia. La excepción son las categorías y los conceptos: su color solo ayuda a reconocerlos.
2. **El cuadre está siempre a la vista.** `Dinero = Por remitir + Fondos locales`.
3. **Las cifras mandan.** Montos alineados a la derecha, con dígitos de igual ancho.
4. **Registrar rápido.** Un sobre se anota sin salir de una sola pantalla.
5. **Nada se pierde en silencio.** Avisar antes de descartar, borrar o sobrescribir.

## 3. Color

| Nombre | Uso |
| --- | --- |
| Azul | Cabecera de Inicio e Iglesia, acción principal |
| Jade | Lo que es de la iglesia |
| Oro | Lo que se remite al campo |
| Error | Sobregiros, saldos negativos y eliminar |

Jade y oro tienen un tono para rellenos y otro, más oscuro, para texto. Los valores exactos están en
`Marca`. Las categorías y los conceptos usan los doce tonos de `lib/ui/marcas.dart`, comprobados para
daltonismo en claro y oscuro, siempre con el nombre al lado. Un estado nunca se comunica solo con color: lleva palabra o icono.
El modo oscuro tiene sus propios tonos. El modo Sistema sigue la apariencia de la plataforma.

## 4. Tipografía

La letra de fábrica es **Archivo**, con una versión estrecha para las cifras. En
**Iglesia > Aplicación** se puede elegir también Inter, DM Sans, IBM Plex Sans, Public Sans o
Atkinson Hyperlegible. Todas tienen licencia OFL y van incluidas en `assets/fonts/`.
Los PDF usan siempre Archivo, para que los informes salgan iguales en cualquier teléfono.

Los iconos son **Hugeicons 4.5 Stroke Rounded** (licencia MIT). Están en `lib/ui/iconos.dart`;
no use `Icons` de Material.

| Estilo | Tamaño / peso | Uso |
| --- | --- | --- |
| Cifra principal | 32 / 600 | Dinero en caja y bancos |
| Título | 20 / 600 | Título de pantalla y de sección |
| Cuerpo | 16 / 400 | Listas y formularios |
| Apoyo | 13 / 400 | Fechas, cuentas, notas |

Montos con `FontFeature.tabularFigures()`. Respetar el tamaño de letra del sistema.

## Pantallas anchas

Las medidas son en píxeles lógicos, después de aplicar el tamaño elegido. Están en `lib/ui/adaptable.dart`.

| Ancho | Distribución |
| --- | --- |
| Menos de 600 | Barra abajo, una columna |
| 600 o más | Barra al costado (88) |
| 840 libres o más | Dos columnas en las páginas principales, hasta 1152 |

- Una lista o un formulario no pasa de 752. Use `margen(context)` como relleno, no un `EdgeInsets` fijo.
- Para dos columnas use `Columnas`. En el teléfono las apila en el mismo orden.
- Cada pantalla debe caber en 320: es el mínimo que limita cuánto se puede agrandar.
- Un campo de texto nuevo lleva `menuDeTexto` y `lupa`; sin ellos, el menú de copiar sale corrido.

## 5. Espacio y forma

- Escala: 4, 8, 12, 16, 24, 32.
- Margen de pantalla 16. Texto alineado a la izquierda, montos a la derecha.
- Radio 8 en campos y botones, 12 en hojas.
- Listas con separadores. Tarjeta solo para un grupo que se lee como unidad.
- Área táctil mínima de 48 × 48.

## Movimiento

Las animaciones solo muestran qué cambió. Duran 220 ms, no se repiten y no retrasan ningún toque. Use
las piezas de `lib/animaciones.dart`:

| Pieza | Para qué |
| --- | --- |
| `Aparecer(clave, child:)` | Cambiar de página, de vista o de mes |
| `Acomodar(child:)` | Algo que aparece o desaparece dentro de una tarjeta. `Grupo` ya la incluye |
| `Deslizar(valor, construir)` | Barras y proporciones |
| `Caja` | Color o tamaño de una marca de selección |

No necesitan consultar la preferencia: `EnlaceApp` la aplica a toda la app, también a las animaciones
de Flutter. La pantalla de bloqueo no se anima, para no dejar ver los datos al taparlos.

## 6. Elemento distintivo: la barra de cuadre

Una barra con corte diagonal dividida en proporción, al inicio de Inicio. Mide 32 de alto, con el margen de la página y las esquinas exteriores redondeadas a 8. En la bienvenida y la entrada va de borde a borde y mide 44. En todas, las esquinas del corte llevan un redondeo de 6, menor en las barras finas. El mismo corte está en el icono y en los informes. Es la identidad contable hecha visible.

```
Dinero en caja y bancos
RD$ 427,753.00                          Cuadrado ✓
[■■■■■■■■■■■■■■■■■■■■■■■■■|░░░░░░░░░░░░░░░░░░]
 Fondos de la iglesia       Por remitir
 RD$ 241,980.00             RD$ 185,773.00
```

(Cifras de los datos de ejemplo.) Si descuadra, aparece un tramo en `Alerta` con la diferencia y
el enlace a la causa probable (saldos iniciales).

## 7. Organización

Cuatro páginas y un botón central. Cada cosa vive en un solo lugar.

| Lugar | Responde a | Contiene |
| --- | --- | --- |
| Inicio | ¿Cuánto hay, de quién es y cuadra? | Barra de cuadre, por hacer, agenda, el mes |
| Libro | ¿Qué pasó con el dinero? | Movimientos, fondos, cuentas, cultos |
| Registrar | Anotar algo | Sobre, gasto, conteo, mover dinero, pedir y planificar |
| Informes | ¿Qué entrego? | Cierre del mes, PDF, análisis, presupuesto, Excel |
| Iglesia | ¿Quiénes somos y cómo trabaja la app? | Perfil, responsables, reglas, aplicación, datos, sesión |

- Los formularios llevan la etiqueta encima del campo y un pie fijo con el total y el botón.
- Al guardar un sobre, el formulario queda listo para el siguiente. Compartir el recibo es un botón del aviso, no una pregunta.
- Los aportantes se ven como `A001` y los sobres como `S-0001`.
- El sobre trae puestos Diezmo y Ofrenda; los demás conceptos se agregan, en el orden elegido en Reglas.
  Lo que se deja en blanco no se guarda.
- Los avisos salen encima del pie, para no tapar el botón de guardar.

**Informes en PDF.** Membrete de cuatro líneas con el logo de la iglesia local, tablas con filetes y
firmas al final. Tesorero y primer anciano siempre; Mayordomía y diácono, si se piden.

**Análisis.** Cada gráfico lleva de título su conclusión. Un solo eje, leyenda con cifras y una tabla
equivalente en el resumen anual.

## 8. Texto en pantalla

- Español, frases cortas, sin tecnicismos. Sin mayúsculas sostenidas ni puntos medios (·).
- El botón dice lo que hace: "Guardar sobre", "Crear respaldo", "Restaurar".
- El aviso repite el verbo: "Sobre S-0012 guardado".
- Errores: qué pasó y cómo resolverlo. "Escriba el monto. Ejemplo: 1,250.50".
- Listas vacías invitan a actuar: "Sin ingresos en enero. Toque + para anotar un sobre".

## 9. Revisión contra lo genérico

Se descartaron: fondo crema con acento terracota, fondo negro con verde brillante, y el tablero de
tarjetas idénticas. La decisión propia de esta app es que color y barra
representan la regla contable de la tesorería: fondos locales frente a dinero del campo.
