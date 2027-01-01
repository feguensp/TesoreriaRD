// Animaciones de la app. Son cortas y solo muestran qué cambió: no se repiten ni hacen esperar.
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

/// Preferencia de Aplicación. La guarda PreferenciaTema.
bool animaciones = true;

const _ritmo = Duration(milliseconds: 220);
const _curva = Curves.easeOutCubic;

/// Hace que Flutter trate la preferencia como la opción de Android «Quitar animaciones»: también
/// quedan quietos los cambios de pantalla, las hojas, los diálogos y los menús. Los indicadores de
/// carga siguen girando.
mixin AnimacionesOpcionales on SemanticsBinding {
  @override
  bool get disableAnimations => !animaciones || super.disableAnimations;
}

class EnlaceApp extends WidgetsFlutterBinding with AnimacionesOpcionales {
  static bool _iniciado = false;

  /// Sustituye a WidgetsFlutterBinding.ensureInitialized() en main().
  static void iniciar() {
    if (_iniciado) return;
    _iniciado = true;
    EnlaceApp();
  }
}

/// Muestra el contenido poco a poco cada vez que cambia la [clave]; al abrirse, aparece ya completo.
/// Lo anterior se quita en el acto, así que nunca hay dos copias de una pantalla.
class Aparecer extends StatefulWidget {
  const Aparecer(this.clave, {super.key, required this.child});
  final Object clave;
  final Widget child;
  @override
  State<Aparecer> createState() => _AparecerState();
}

class _AparecerState extends State<Aparecer> with SingleTickerProviderStateMixin {
  late final _control = AnimationController(vsync: this, duration: _ritmo, value: 1);
  late final _opacidad = CurvedAnimation(parent: _control, curve: _curva);

  @override
  void didUpdateWidget(Aparecer anterior) {
    super.didUpdateWidget(anterior);
    if (anterior.clave != widget.clave) _control.forward(from: 0);
  }

  @override
  void dispose() {
    _opacidad.dispose();
    _control.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      FadeTransition(opacity: _opacidad, alwaysIncludeSemantics: true, child: widget.child);
}

/// Crece o se encoge con suavidad cuando aparece o desaparece algo dentro.
class Acomodar extends StatelessWidget {
  const Acomodar({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => AnimatedSize(
    duration: _ritmo,
    curve: _curva,
    alignment: Alignment.topCenter,
    child: child,
  );
}

/// Lleva un número de su valor anterior al nuevo. La primera vez se muestra directo.
class Deslizar extends StatelessWidget {
  const Deslizar(this.valor, this.construir, {super.key});
  final double valor;
  final Widget Function(double valor) construir;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(end: valor),
    duration: _ritmo,
    curve: _curva,
    builder: (_, v, _) => construir(v),
  );
}

/// Caja que cambia de color y de tamaño con suavidad.
class Caja extends StatelessWidget {
  const Caja({super.key, this.ancho, this.alto, required this.color, required this.radio, this.child});
  final double? ancho;
  final double? alto;
  final Color color;
  final double radio;
  final Widget? child;
  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: _ritmo,
    curve: _curva,
    width: ancho,
    height: alto,
    decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(radio)),
    child: child,
  );
}
