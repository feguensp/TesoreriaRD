// Tamaño de la interfaz y distribución en pantallas anchas.
import 'dart:math';

import 'package:flutter/material.dart';

import '../tema.dart';

/// Desde este ancho, la barra de abajo pasa al costado.
const anchoBarraLateral = 600.0;

/// Desde este ancho libre, las páginas principales van en dos columnas.
const anchoDosColumnas = 840.0;

/// Ancho máximo de una lista o un formulario, y de una página en dos columnas.
const _lectura = 752.0;
const _pagina = 1152.0;

/// Con menos ancho, los montos y botones ya no caben: limita cuánto se puede agrandar.
const anchoMinimo = 320.0;

bool dosColumnas(BuildContext context) => MediaQuery.sizeOf(context).width >= anchoDosColumnas;

/// Espacio que sobra a cada lado en una pantalla ancha.
double orilla(BuildContext context, {bool pagina = false}) {
  final maximo = pagina && dosColumnas(context) ? _pagina : _lectura;
  return max(0, (MediaQuery.sizeOf(context).width - maximo) / 2);
}

/// Margen de una lista: centra su contenido sin achicar la zona que se desliza.
EdgeInsets margen(
  BuildContext context, {
  double lado = 16,
  double arriba = 4,
  double abajo = 24,
  bool pagina = false,
}) {
  final x = lado + orilla(context, pagina: pagina);
  return EdgeInsets.fromLTRB(x, arriba, x, abajo);
}

/// Una columna en el teléfono; dos en una pantalla ancha.
class Columnas extends StatelessWidget {
  const Columnas(this.una, this.otra, {super.key});

  /// Reparte una lista entre las dos, conservando el orden de lectura por filas.
  factory Columnas.repartir(BuildContext context, List<Widget> lista) {
    if (!dosColumnas(context)) return Columnas(lista, const []);
    return Columnas(
      [for (var i = 0; i < lista.length; i += 2) lista[i]],
      [for (var i = 1; i < lista.length; i += 2) lista[i]],
    );
  }

  final List<Widget> una;
  final List<Widget> otra;

  @override
  Widget build(BuildContext context) {
    Widget columna(List<Widget> hijos) =>
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: hijos);
    if (!dosColumnas(context)) return columna([...una, ...otra]);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: columna(una)),
        const SizedBox(width: 24),
        Expanded(child: columna(otra)),
      ],
    );
  }
}

/// El mayor tamaño que admite una pantalla, en por ciento. [lado] es su lado menor sin escalar.
int escalaMaxima(double lado) =>
    (lado / anchoMinimo * 10).floor().clamp(10, escalas.last ~/ 10) * 10;

/// Agranda o reduce toda la interfaz: letra, iconos, botones y espacios.
/// La app se dibuja como si la pantalla fuera más chica o más grande y luego se ajusta.
class Escalado extends StatelessWidget {
  const Escalado({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final e = min(TemaActual.de(context).escala, escalaMaxima(mq.size.shortestSide)) / 100;
    // Siempre con la misma estructura: cambiar de tamaño no cierra pantallas ni borra formularios.
    return FittedBox(
      fit: BoxFit.fill,
      child: SizedBox.fromSize(
        size: mq.size / e,
        child: MediaQuery(
          data: mq.copyWith(
            size: mq.size / e,
            devicePixelRatio: mq.devicePixelRatio * e,
            padding: mq.padding / e,
            viewPadding: mq.viewPadding / e,
            viewInsets: mq.viewInsets / e,
            systemGestureInsets: mq.systemGestureInsets / e,
          ),
          child: _Medida(mq.size.shortestSide, child: child),
        ),
      ),
    );
  }
}

/// Lado menor de la pantalla sin escalar.
class _Medida extends InheritedWidget {
  const _Medida(this.lado, {required super.child});
  final double lado;
  @override
  bool updateShouldNotify(_Medida anterior) => anterior.lado != lado;
}

int escalaMaximaDe(BuildContext context) => escalaMaxima(
  context.dependOnInheritedWidgetOfExactType<_Medida>()?.lado ??
      MediaQuery.sizeOf(context).shortestSide,
);

/// Menú de copiar y pegar, en su sitio con cualquier tamaño.
/// Flutter mide el campo en la pantalla real y lo mezcla con distancias sin escalar. Aquí los puntos
/// se pasan a la medida de la app y se compensa el desplazamiento que Flutter resta al menú.
Widget menuDeTexto(BuildContext context, EditableTextState estado) {
  final capa = Overlay.of(context).context.findRenderObject()! as RenderBox;
  final real = estado.renderEditable.localToGlobal(Offset.zero);
  final resta = capa.globalToLocal(real) - real;
  final puntos = estado.contextMenuAnchors;
  final segundo = puntos.secondaryAnchor;
  return Transform.translate(
    offset: -resta,
    child: AdaptiveTextSelectionToolbar.buttonItems(
      buttonItems: estado.contextMenuButtonItems,
      anchors: TextSelectionToolbarAnchors(
        primaryAnchor: puntos.primaryAnchor + resta,
        secondaryAnchor: segundo == null ? null : segundo + resta,
      ),
    ),
  );
}

/// La lupa usa posiciones de la pantalla real: solo sirve al 100 %.
TextMagnifierConfiguration? lupa(BuildContext context) =>
    (context.dependOnInheritedWidgetOfExactType<TemaActual>()?.notifier?.escala ?? 100) == 100
    ? null
    : TextMagnifierConfiguration.disabled;
