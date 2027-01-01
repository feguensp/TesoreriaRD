// Idioma de la interfaz. No usa Flutter: también lo usan las reglas contables y los PDF.
import 'idioma_en.dart';
import 'idioma_fr.dart';

/// El español es el idioma principal: sus textos están en el código y son la clave del diccionario.
/// Para agregar otro idioma: un valor aquí, su diccionario en [_diccionarios] y las formas
/// propias (fechas, conjunciones) donde se use [segun].
enum Idioma {
  es('Español'),
  en('English'),
  fr('Français');

  const Idioma(this.nombre);

  /// Nombre en el propio idioma.
  final String nombre;
}

/// Idioma en uso. Se elige en Aplicación; lo guarda PreferenciaTema.
Idioma idioma = Idioma.es;

const Map<Idioma, Map<String, String>> _diccionarios = {Idioma.en: ingles, Idioma.fr: frances};

/// Traduce un texto de la app. [es] es el texto en español, con {0}, {1}… donde van los [valores].
String tr(String es, [List<Object?> valores = const []]) {
  final texto = _diccionarios[idioma]?[es] ?? es;
  if (valores.isEmpty) return texto;
  return texto.replaceAllMapped(RegExp(r'(\b[Dd]e )?\{(\d+)\}'), (m) {
    final valor = '${valores[int.parse(m[2]!)]}';
    final de = m[1] ?? '';
    return idioma == Idioma.fr && de.isNotEmpty && _vocal.hasMatch(valor)
        ? '${de[0]}’$valor' // «d’avril»
        : '$de$valor';
  });
}

final _vocal = RegExp('^[aeiouyhàâéèêëîïôûœ]', caseSensitive: false);

/// Traduce un valor guardado en el libro: un método, un estado o un nombre de fábrica.
/// Lo que escribió la persona no está en el diccionario y queda igual. El libro no cambia.
String trDato(Object? valor) => tr('${valor ?? ''}');

/// Para formas que no se traducen palabra por palabra, como las fechas.
T segun<T>({required T es, required T en, required T fr}) => switch (idioma) {
  Idioma.es => es,
  Idioma.en => en,
  Idioma.fr => fr,
};
