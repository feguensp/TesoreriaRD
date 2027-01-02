# Traducción

La app está en español, su idioma principal, en inglés y en francés. Este documento explica cómo agregar o
corregir textos, qué no se traduce y cómo sumar otro idioma.

## Para quien usa la app

El idioma se cambia en **Iglesia > Aplicación > Idioma**, también desde los ajustes de la pantalla de
acceso. El cambio se aplica al instante y se guarda en el teléfono, no en el libro: vale para todos los
perfiles, y restaurar un respaldo no lo altera. La app empieza en español aunque el teléfono esté en
otro idioma.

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
| [lib/idioma_fr.dart](../lib/idioma_fr.dart) | Diccionario francés |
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
| Forma que no se traduce palabra por palabra | `segun` | `segun(es: '$dia de $mes', en: '$mes $dia', fr: '$dia $mes')` |

## Agregar o cambiar un texto

1. Escriba el texto en español dentro de `tr('…')`.
2. Agregue la misma clave, idéntica, en `lib/idioma_en.dart` y en `lib/idioma_fr.dart`.
3. Ejecute `flutter test test/idioma_test.dart`.

Para corregir una traducción, cambie el valor en su diccionario. Si cambia el español, cambie también
la clave en los dos.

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
- Las cuentas, los conceptos, los departamentos y las categorías se muestran con `.rotulo`, que traduce
  solo el nombre de fábrica de ese mismo identificador (`rotuloDe`). Lo que la persona agregó o cambió
  se muestra como lo escribió, aunque coincida con otro texto de la app.
- Si cambia un nombre de fábrica, agregue el anterior a `_nombresAnteriores` en `lib/modelos.dart` y
  conserve su traducción: los libros existentes lo siguen usando.
- Al editar en otro idioma un nombre de fábrica sin cambiarlo, se conserva el original en español.

Excepción: la descripción que la app genera al registrar un depósito (`Depósito: …`) se guarda en el
idioma del momento.

## Qué no se traduce

- «Tesorería RD», «Radio Amanecer», los nombres de los campos y los de los bancos.
- Los nombres, notas y descripciones que escribe la persona.
- Los nombres de los archivos que genera la app, como `Informe_…pdf` y `Respaldo_…json`.
- Los montos: `RD$ 1,250.50` se escribe igual en todos los idiomas.

## Fechas

| Función | Español | Inglés | Francés |
| --- | --- | --- | --- |
| `fechaCorta` | 27/03/2027 | Mar 27, 2027 | 27/03/2027 |
| `fechaBreve` | Sáb. 27 mar. | Sat, Mar 27 | Sam. 27 mars |
| `fechaLarga` | Sábado 27 de marzo | Saturday, March 27 | Samedi 27 mars |
| `mesAnio` | marzo de 2027 | March 2027 | mars 2027 |

En inglés la fecha lleva el nombre del mes porque 03/04 puede leerse como 4 de marzo o 3 de abril.

## Particularidades del francés

- **Elisión.** `tr` convierte «de {0}» en «d’…» si el valor empieza por vocal o h: «Clôture d’avril». En
  el diccionario se escribe siempre `de {0}`. Con «que», «le» y otras palabras no lo hace: evítelas
  delante de un hueco.
- **Espacio duro** (U+00A0) antes de `:` `;` `?` `!` `%` y dentro de « », para que el signo no quede solo
  en la línea siguiente.
- **Apóstrofo** tipográfico (’). Así tampoco hay que escaparlo en el código.
- **Textos cortos en los botones.** El francés ocupa más: por eso los formularios dicen solo
  «Enregistrer».

## Glosario

Use siempre el mismo término. Si su campo usa otro, cámbielo en todo el diccionario.

| Español | Inglés | Francés |
| --- | --- | --- |
| Diezmo | Tithe | Dîme |
| Ofrenda de gratitud | Thank offering | Offrande de reconnaissance |
| Fondo de Inversión | Investment Fund | Fonds d’investissement |
| Recolección | Ingathering | Collecte missionnaire |
| Misión Mundial | World Mission | Mission mondiale |
| Campo | Conference | Mission |
| Sábado (día de culto) | Sabbath | Sabbat |
| Culto | Service | Culte |
| Sobre | Envelope | Enveloppe |
| Aportante | Contributor | Donateur |
| Ingresos | Income | Recettes |
| Egresos | Disbursements | Décaissements |
| Gastos | Expenses | Dépenses |
| Remesa | Remittance | Versement |
| Traslado | Transfer | Transfert |
| Conteo | Count | Comptage |
| Conciliación | Reconciliation | Rapprochement |
| Partidas en tránsito | Items in transit | Opérations en transit |
| Cuadrado | Balanced | Équilibré |
| Junta | Board | Comité |
| Acta | Minutes | Procès-verbal (PV) |
| Primer anciano | Head elder | Premier ancien |
| Diácono | Deacon | Diacre |
| Mayordomía | Stewardship | Gestion chrétienne |
| Club de Conquistadores | Pathfinder Club | Club des Éclaireurs |
| Club de Guías Mayores | Master Guide Club | Club des Chef-Guides |
| Club de Aventureros | Adventurer Club | Club des Aventuriers |

El español trata a la persona de «usted». El inglés usa frases cortas y mayúscula solo al comienzo,
salvo en nombres propios. El francés trata de «vous».

## Agregar otro idioma

Por ejemplo, portugués:

1. En `lib/idioma.dart`, agregue `pt('Português')` a `Idioma`. El nombre corto debe ser el código ISO del
   idioma, porque también lo usa Flutter para sus propios textos.
2. Cree `lib/idioma_pt.dart` con las mismas claves que los otros y agréguelo a `_diccionarios`.
3. Agregue el parámetro `pt` a `segun`. El compilador señala cada lugar que falta completar.
4. En `test/idioma_test.dart`, agréguelo a `diccionarios` y a `_espanol`. Las comprobaciones se repiten solas
   para cada idioma.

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
- una traducción quedó en español, o cambia los saltos de línea o los espacios de los extremos;
- en francés falta el espacio duro antes de `:` `;` `?` `!` o dentro de « »;
- un archivo de `lib/ui` tiene un texto en español fuera de `tr`;
- cambiar de idioma modifica el libro;
- queda español o un texto no cabe en las pantallas que recorre en cada idioma.

En GitHub se ejecuta aparte, en el trabajo **Traducciones** de `checks.yml`.

El español se reconoce por sus tildes y por palabras como «de» o «para»: un texto sin ellas, como
«Guardar», puede pasar. El recorrido tampoco abre todas las pantallas ni los diálogos.
