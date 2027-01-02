import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import 'animaciones.dart' as anim;
import 'idioma.dart';
import 'ui/iconos.dart';

/// Letras que se pueden elegir en Aplicación. La primera es la de fábrica.
const fuentes = [
  'Archivo',
  'Inter',
  'DM Sans',
  'IBM Plex Sans',
  'Public Sans',
  'Atkinson Hyperlegible',
];

/// Tamaños de la interfaz que se pueden elegir, en por ciento.
const escalas = [80, 90, 100, 110, 120, 130, 140, 150, 160];

/// Preferencia del dispositivo, independiente del perfil y del libro contable.
class PreferenciaTema extends ValueNotifier<ThemeMode> {
  PreferenciaTema({Directory? directorio}) : _directorio = directorio, super(ThemeMode.system);
  final Directory? _directorio;
  Future<void> _cola = Future.value();

  String _fuente = fuentes.first;
  String get fuente => _fuente;

  int _escala = 100;
  int get escala => _escala;

  Future<File> _archivo(String nombre) async {
    final dir = _directorio ?? await getApplicationSupportDirectory();
    return File('${dir.path}/$nombre.txt');
  }

  Future<String> _leer(String nombre) async {
    try {
      final archivo = await _archivo(nombre);
      return await archivo.exists() ? (await archivo.readAsString()).trim() : '';
    } catch (_) {
      return '';
    }
  }

  Future<void> _escribir(String nombre, String valor) {
    final guardado = _cola.then((_) async {
      final archivo = await _archivo(nombre);
      final temporal = File('${archivo.path}.tmp');
      await temporal.writeAsString(valor, flush: true);
      await temporal.rename(archivo.path);
    });
    _cola = guardado.catchError((Object _) {});
    return guardado;
  }

  Future<void> cargar() async {
    final fuente = await _leer('fuente');
    _fuente = fuentes.contains(fuente) ? fuente : fuentes.first;
    final escala = int.tryParse(await _leer('escala'));
    _escala = escalas.contains(escala) ? escala! : 100;
    anim.animaciones = await _leer('animaciones') != 'no';
    _directorioOrden = await _leer('directorio');
    final nombre = await _leer('tema');
    final elegido = await _leer('idioma');
    idioma = Idioma.values.where((i) => i.name == elegido).firstOrNull ?? Idioma.es;
    value = ThemeMode.values.where((modo) => modo.name == nombre).firstOrNull ?? ThemeMode.system;
  }

  Future<void> elegirIdioma(Idioma nuevo) {
    idioma = nuevo;
    notifyListeners();
    // Las pantallas ya abiertas no dependen del tema: se redibujan todas, sin perder su estado.
    void redibujar(Element e) {
      e.markNeedsBuild();
      e.visitChildren(redibujar);
    }

    WidgetsBinding.instance.rootElement?.visitChildren(redibujar);
    return _escribir('idioma', nuevo.name);
  }

  Future<void> elegir(ThemeMode modo) {
    value = modo;
    return _escribir('tema', modo.name);
  }

  Future<void> elegirEscala(int nueva) {
    _escala = nueva;
    notifyListeners();
    return _escribir('escala', '$nueva');
  }

  String _directorioOrden = '';

  /// Orden elegido en el directorio de aportantes.
  String get ordenDirectorio => _directorioOrden;

  Future<void> elegirOrdenDirectorio(String orden) {
    _directorioOrden = orden;
    notifyListeners();
    return _escribir('directorio', orden);
  }

  bool get animaciones => anim.animaciones;

  Future<void> elegirAnimaciones(bool activas) {
    anim.animaciones = activas;
    notifyListeners();
    return _escribir('animaciones', activas ? 'si' : 'no');
  }

  Future<void> elegirFuente(String nombre) {
    _fuente = nombre;
    notifyListeners();
    return _escribir('fuente', nombre);
  }
}

class TemaActual extends InheritedNotifier<PreferenciaTema> {
  const TemaActual({super.key, required PreferenciaTema preferencia, required super.child})
    : super(notifier: preferencia);

  static PreferenciaTema de(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<TemaActual>()!.notifier!;

  static PreferenciaTema? talVez(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<TemaActual>()?.notifier;
}

/// Colores propios de la app. El color dice de quién es el dinero: jade, de la iglesia; oro, del campo.
class Marca extends ThemeExtension<Marca> {
  const Marca({
    required this.azul,
    required this.jade,
    required this.oro,
    required this.suave,
    required this.linea,
    required this.borde,
    required this.iglesia,
    required this.campo,
    required this.gasto,
    required this.cifras,
  });

  /// Fondo de las cabeceras, oscuro en los dos temas.
  final Color azul;
  final Color jade;
  final Color oro;

  /// Texto de apoyo.
  final Color suave;
  final Color linea;
  final Color borde;

  /// Barras de los gráficos.
  final Color iglesia;
  final Color campo;
  final Color gasto;

  /// Familia de los montos.
  final String cifras;

  static Marca de(BuildContext context) => Theme.of(context).extension<Marca>() ?? _clara;

  @override
  Marca copyWith() => this;
  @override
  Marca lerp(Marca? otra, double t) {
    if (otra == null) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t)!;
    return Marca(
      azul: c(azul, otra.azul),
      jade: c(jade, otra.jade),
      oro: c(oro, otra.oro),
      suave: c(suave, otra.suave),
      linea: c(linea, otra.linea),
      borde: c(borde, otra.borde),
      iglesia: c(iglesia, otra.iglesia),
      campo: c(campo, otra.campo),
      gasto: c(gasto, otra.gasto),
      cifras: t < 0.5 ? cifras : otra.cifras,
    );
  }
}

const _clara = Marca(
  azul: Color(0xFF13263F),
  jade: Color(0xFF2CC7A3),
  oro: Color(0xFFFFBF47),
  suave: Color(0xFF536170),
  linea: Color(0xFFD9E1E6),
  borde: Color(0xFF8C9AA6),
  iglesia: Color(0xFF0F9C7C),
  campo: Color(0xFFE8A317),
  gasto: Color(0xFF2C68B8),
  cifras: 'Archivo Estrecha',
);

/// Solo Archivo tiene una variante estrecha para los montos.
String _familiaCifras(String fuente) => fuente == 'Archivo' ? 'Archivo Estrecha' : fuente;

const _tabular = [FontFeature.tabularFigures()];

ThemeData temaTesoreria(Brightness brillo, [String fuente = 'Archivo']) {
  final oscuro = brillo == Brightness.dark;
  final marca = Marca(
    azul: oscuro ? const Color(0xFF0E1C2F) : _clara.azul,
    jade: _clara.jade,
    oro: _clara.oro,
    suave: oscuro ? const Color(0xFFA3B1BE) : _clara.suave,
    linea: oscuro ? const Color(0xFF2C3A48) : _clara.linea,
    borde: oscuro ? const Color(0xFF6C7C8B) : _clara.borde,
    iglesia: oscuro ? const Color(0xFF17A886) : _clara.iglesia,
    campo: oscuro ? const Color(0xFFC98A12) : _clara.campo,
    gasto: oscuro ? const Color(0xFF4F8AD9) : _clara.gasto,
    cifras: _familiaCifras(fuente),
  );
  final tinta = oscuro ? const Color(0xFFE8EEF3) : const Color(0xFF16222F);
  final fondo = oscuro ? const Color(0xFF15202C) : const Color(0xFFEDF1F4);
  final tarjeta = oscuro ? const Color(0xFF1D2A37) : Colors.white;
  final accion = oscuro ? const Color(0xFFE8EEF3) : _clara.azul;
  final sobreAccion = oscuro ? _clara.azul : Colors.white;
  final esquema = ColorScheme(
    brightness: brillo,
    primary: accion,
    onPrimary: sobreAccion,
    primaryContainer: marca.linea,
    onPrimaryContainer: tinta,
    secondary: oscuro ? const Color(0xFF7BE3C9) : const Color(0xFF0A6652),
    onSecondary: oscuro ? _clara.azul : Colors.white,
    secondaryContainer: marca.linea,
    onSecondaryContainer: tinta,
    tertiary: oscuro ? const Color(0xFFFFD080) : const Color(0xFF7A4F00),
    onTertiary: oscuro ? _clara.azul : Colors.white,
    tertiaryContainer: oscuro ? const Color(0xFF463611) : const Color(0xFFFFEECB),
    onTertiaryContainer: oscuro ? const Color(0xFFFFE3A8) : const Color(0xFF4A3000),
    error: oscuro ? const Color(0xFFFF9F96) : const Color(0xFFB3261E),
    onError: oscuro ? const Color(0xFF4A211E) : Colors.white,
    errorContainer: oscuro ? const Color(0xFF4A211E) : const Color(0xFFFBE3E0),
    onErrorContainer: oscuro ? const Color(0xFFFFDAD6) : const Color(0xFF6E1611),
    surface: fondo,
    onSurface: tinta,
    onSurfaceVariant: marca.suave,
    surfaceContainerLowest: tarjeta,
    surfaceContainerLow: tarjeta,
    surfaceContainer: tarjeta,
    surfaceContainerHigh: tarjeta,
    surfaceContainerHighest: marca.linea,
    outline: marca.borde,
    outlineVariant: marca.linea,
  );
  TextStyle e(double tamano, double alto, FontWeight peso, [Color? color]) => TextStyle(
    fontFamily: fuente,
    fontSize: tamano,
    height: alto / tamano,
    fontWeight: peso,
    letterSpacing: 0,
    color: color ?? tinta,
    fontFeatures: _tabular,
  );
  const w5 = FontWeight.w500, w6 = FontWeight.w600;
  final forma = RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));
  OutlineInputBorder borde(Color color, [double ancho = 1]) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(10),
    borderSide: BorderSide(color: color, width: ancho),
  );
  return ThemeData(
    colorScheme: esquema,
    extensions: [marca],
    useMaterial3: true,
    fontFamily: fuente,
    scaffoldBackgroundColor: fondo,
    textTheme: TextTheme(
      displayLarge: e(50, 58, w6),
      displayMedium: e(38, 42, w6),
      displaySmall: e(29, 32, w6),
      headlineLarge: e(28, 34, w6),
      headlineMedium: e(28, 34, w6),
      headlineSmall: e(24, 30, w6),
      titleLarge: e(21, 25, w6),
      titleMedium: e(16, 22, w6),
      titleSmall: e(14.5, 20, w6),
      bodyLarge: e(16, 21, w5),
      bodyMedium: e(14.5, 20, w5),
      bodySmall: e(13.5, 18, w5, marca.suave),
      labelLarge: e(15, 20, w6),
      labelMedium: e(12.5, 16, w5),
      labelSmall: e(12, 14, w5, marca.suave),
    ),
    appBarTheme: AppBarTheme(
      centerTitle: false, // iOS lo centra si no se indica
      backgroundColor: fondo,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      titleSpacing: 4,
      titleTextStyle: e(21, 25, w6),
    ),
    cardTheme: CardThemeData(
      color: tarjeta,
      elevation: 0,
      margin: const EdgeInsets.symmetric(vertical: 4),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    dividerTheme: DividerThemeData(color: marca.linea, thickness: 1, space: 24),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: tarjeta,
      hintStyle: TextStyle(color: marca.suave),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      border: borde(marca.borde),
      enabledBorder: borde(marca.borde),
      focusedBorder: borde(accion, 2),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 50),
        shape: forma,
        textStyle: e(16, 21, w6),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 50),
        shape: forma,
        foregroundColor: accion,
        side: BorderSide(color: accion, width: 1.5),
        textStyle: e(16, 21, w6),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: accion,
        minimumSize: const Size(48, 48),
        textStyle: e(15, 20, w6),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: Colors.transparent,
      selectedColor: accion,
      showCheckmark: false,
      labelStyle: e(
        14.5,
        20,
        w6,
        WidgetStateColor.resolveWith((s) => s.contains(WidgetState.selected) ? sobreAccion : tinta),
      ),
      side: BorderSide(color: marca.borde),
      shape: const StadiumBorder(),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStatePropertyAll(tarjeta),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? accion : marca.borde,
      ),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: marca.jade,
      linearTrackColor: marca.linea,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: fondo,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: fondo,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      titleTextStyle: e(21, 26, w6),
      contentTextStyle: e(15, 21, w5),
    ),
    listTileTheme: ListTileThemeData(
      iconColor: marca.suave,
      titleTextStyle: e(16, 21, w5),
      subtitleTextStyle: e(13.5, 18, w5, marca.suave),
      // Montos al final de cada fila: Material los pone a 11 px.
      leadingAndTrailingTextStyle: e(16, 21, w6).copyWith(fontFamily: marca.cifras),
    ),
    actionIconTheme: ActionIconThemeData(
      backButtonIconBuilder: (_) => const Icono(Iconos.atras),
      closeButtonIconBuilder: (_) => const Icono(Iconos.quitar),
    ),
    // El gesto «atrás» predictivo cierra rutas aunque la app esté bloqueada (ver GuardiaBloqueo).
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {TargetPlatform.android: FadeForwardsPageTransitionsBuilder()},
    ),
  );
}
