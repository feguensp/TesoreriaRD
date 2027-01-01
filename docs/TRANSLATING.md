# Traducción

La app está en español, su idioma principal, y en inglés. Este documento explica cómo agregar o
corregir textos, qué no se traduce y cómo sumar otro idioma.

## Para quien usa la app

El idioma se cambia en **Iglesia > Aplicación > Idioma**, también desde los ajustes de la pantalla de
acceso. El cambio se aplica al instante y se guarda en el teléfono, no en el libro: vale para todos los
perfiles, y restaurar un respaldo no lo altera. La app empieza en español aunque el teléfono esté en
inglés.

Cambian las pantallas, los avisos de la agenda, los informes en PDF y el Excel.

## Cómo funciona

El texto en español está en el código y es la clave del diccionario:

```dart
Text(tr('Guardar sobre'))                     // «Save envelope» en inglés
tr('Conteo sin confirmar: {0}', [fecha])      // {0}, {1}… se sustituyen por los valores
```

Si falta una traducción, se muestra el texto en español.

| Archivo | Contenido |
| --- | --- |
| [lib/idioma.dart](../lib/idioma.dart) | Idiomas disponibles, idioma en uso y las funciones `tr`, `trDato` y `segun` |
| [lib/idioma_en.dart](../lib/idioma_en.dart) | Diccionario inglés |
| [lib/formato.dart](../lib/formato.dart) | Fechas y listas en cada idioma |
| [lib/tema.dart](../lib/tema.dart) | Guarda la elección en `idioma.txt` y redibuja las pantallas abiertas |
| [test/idioma_test.dart](../test/idioma_test.dart) | Comprobaciones |

### Qué función usar

| Caso | Use | Ejemplo |
| --- | --- | --- |
| Texto escrito en el código | `tr` | `tr('Faltan {0}', [monto])` |
| Valor guardado en el libro | `trDato` | `trDato(egreso.metodo)` |
| Nombre de cuenta, concepto, departamento o categoría | `.rotulo` | `concepto.rotulo` |
| Fecha | Las funciones de `formato.dart` | `fechaCorta(f)`, `mesAnio(mes, anio)` |
| Forma que no se traduce palabra por palabra | `segun` | `segun(es: '$dia de $mes', en: '$mes $dia')` |

## Agregar o cambiar un texto

1. Escriba el texto en español dentro de `tr('…')`.
2. Agregue la misma clave, idéntica, en `lib/idioma_en.dart`.
3. Ejecute `flutter test test/idioma_test.dart`.

Para corregir solo el inglés, cambie el valor en el diccionario. Si cambia el español, cambie también
la clave.

Tenga en cuenta:

- **Use huecos, no interpolación.** `tr('Faltan $monto')` nunca encuentra su traducción.
- **Traduzca la frase completa.** No una trozos: el orden de las palabras cambia entre idiomas.
- **Llame a `tr` al mostrar el texto.** Una constante o una variable global inicial conserva el idioma
  del arranque; use un getter. Un widget con `tr` tampoco puede ser `const`.
- **Un mismo texto tiene una sola traducción.** Si necesita dos, use frases distintas en español.

## Datos del libro

El libro se guarda siempre en español y cambiar de idioma no lo modifica. Los métodos de pago, los
estados, los roles y los nombres de fábrica se traducen solo al mostrarlos.

- Compare y guarde el valor original (`.nombre`, `'Cheque'`), nunca el traducido.
- Lo que escribió la persona no está en el diccionario y se muestra igual. Si escribe un nombre
  idéntico a uno de fábrica, sí se traduce.
- Al editar en inglés un nombre de fábrica sin cambiarlo, se conserva el original en español.

Excepción: la descripción que la app genera al registrar un depósito (`Depósito: …`) se guarda en el
idioma del momento.

## Qué no se traduce

- «Tesorería ACD», «Radio Amanecer» y los nombres de los bancos.
- Los nombres, notas y descripciones que escribe la persona.
- Los nombres de los archivos que genera la app, como `Informe_…pdf` y `Respaldo_…json`.
- Los montos: `RD$ 1,250.50` se escribe igual en los dos idiomas.

## Fechas

| Función | Español | Inglés |
| --- | --- | --- |
| `fechaCorta` | 27/03/2027 | Mar 27, 2027 |
| `fechaBreve` | Sáb. 27 mar. | Sat, Mar 27 |
| `fechaLarga` | Sábado 27 de marzo | Saturday, March 27 |
| `mesAnio` | marzo de 2027 | March 2027 |

En inglés la fecha lleva el nombre del mes porque 03/04 puede leerse como 4 de marzo o 3 de abril.

## Glosario

Use siempre el mismo término. Si su campo usa otro, cámbielo en todo el diccionario.

| Español | Inglés |
| --- | --- |
| Diezmo | Tithe |
| Ofrenda de gratitud | Thank offering |
| Fondo de Inversión | Investment Fund |
| Recolección | Ingathering |
| Misión Mundial | World Mission |
| Campo | Conference |
| Sábado (día de culto) | Sabbath |
| Culto | Service |
| Sobre | Envelope |
| Aportante | Contributor |
| Ingresos | Income |
| Egresos | Disbursements |
| Gastos | Expenses |
| Remesa | Remittance |
| Traslado | Transfer |
| Conteo | Count |
| Conciliación | Reconciliation |
| Partidas en tránsito | Items in transit |
| Cuadrado | Balanced |
| Junta | Board |
| Acta | Minutes |
| Anciano | Elder |
| Diácono | Deacon |
| Mayordomía | Stewardship |

El español trata a la persona de «usted». El inglés usa frases cortas y mayúscula solo al comienzo,
salvo en nombres propios.

## Agregar otro idioma

Por ejemplo, francés:

1. En `lib/idioma.dart`, agregue `fr('Français')` a `Idioma`. El nombre corto debe ser el código ISO del
   idioma, porque también lo usa Flutter para sus propios textos.
2. Cree `lib/idioma_fr.dart` con las mismas claves que el inglés y agréguelo a `_diccionarios`.
3. Agregue el parámetro `fr` a `segun`. El compilador señala cada lugar que falta completar.
4. Extienda `test/idioma_test.dart`, que hoy comprueba solo el inglés.

La opción aparece sola en la pantalla Aplicación. Las letras incluidas están pensadas para alfabetos
latinos; otro alfabeto, o un idioma de derecha a izquierda, pide más trabajo, también en los PDF.

## Comprobaciones

```powershell
flutter test test/idioma_test.dart
```

La prueba falla si:

- falta la traducción de un texto con `tr` o de un dato de fábrica;
- sobra una traducción que ya no está en el código;
- no coinciden los huecos `{0}`, `{1}`…;
- cambiar de idioma modifica el libro;
- queda español o un texto no cabe en las pantallas que recorre en inglés.

El recorrido no abre todas las pantallas ni los diálogos. Un texto nuevo escrito sin `tr` en una de
ellas no se detecta: revíselo a mano en los dos idiomas.
