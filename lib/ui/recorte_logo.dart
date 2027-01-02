// Encuadre del logo: se mueve y se acerca la imagen bajo un marco cuadrado.
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../gestion.dart';
import '../idioma.dart';
import '../logo.dart';
import 'adaptable.dart';
import 'comunes.dart';

/// Devuelve el PNG cuadrado, o nada si se sale sin aceptar. Libera [imagen] al cerrarse.
class PantallaRecorte extends StatefulWidget {
  const PantallaRecorte(this.imagen, {super.key});
  final ui.Image imagen;
  @override
  State<PantallaRecorte> createState() => _PantallaRecorteState();
}

class _PantallaRecorteState extends State<PantallaRecorte> {
  /// Lado del marco. Un FittedBox lo ajusta a la pantalla, así girarla no mueve el encuadre.
  static const _marco = 300.0;

  late final double _menor = min(widget.imagen.width, widget.imagen.height).toDouble();
  late final _ancho = widget.imagen.width * _marco / _menor;
  late final _alto = widget.imagen.height * _marco / _menor;

  /// Con este acercamiento, el marco abarca justo el lado mínimo.
  late final double _maximo = max(1, _menor / ladoMinimoLogo);
  late final _vista = TransformationController(_matriz(1, Offset(_ancho / 2, _alto / 2)));
  bool _ocupado = false;

  /// Pone el punto [centro] de la imagen en medio del marco, sin dejar huecos en los bordes.
  Matrix4 _matriz(double escala, Offset centro) {
    double mover(double c, double largo) =>
        (_marco / 2 - c * escala).clamp(min(0, _marco - largo * escala), 0);
    return Matrix4.identity()
      ..translateByDouble(mover(centro.dx, _ancho), mover(centro.dy, _alto), 0, 1)
      ..scaleByDouble(escala, escala, 1, 1);
  }

  void _acercar(double escala) =>
      _vista.value = _matriz(escala, _vista.toScene(const Offset(_marco / 2, _marco / 2)));

  Future<void> _aceptar() async {
    if (_ocupado) return;
    setState(() => _ocupado = true);
    try {
      final esquina = _vista.toScene(Offset.zero) * (_menor / _marco);
      final lado = _menor / _vista.value.getMaxScaleOnAxis();
      final Uint8List png = await recortarLogo(widget.imagen, esquina & Size.square(lado));
      if (mounted) Navigator.pop(context, png);
    } catch (e) {
      if (!mounted) return;
      aviso(context, mensajeError(e));
      setState(() => _ocupado = false);
    }
  }

  @override
  void dispose() {
    _vista.dispose();
    widget.imagen.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final marco = Semantics(
      label: tr('Imagen del logo'),
      child: FittedBox(
        child: SizedBox.square(
          dimension: _marco,
          child: ColoredBox(
            // El mismo fondo que tendrá una imagen transparente.
            color: Colors.white,
            child: Stack(
              children: [
                InteractiveViewer(
                  transformationController: _vista,
                  constrained: false,
                  minScale: 1,
                  maxScale: _maximo,
                  child: RawImage(
                    image: widget.imagen,
                    width: _ancho,
                    height: _alto,
                    fit: BoxFit.fill,
                    filterQuality: FilterQuality.medium,
                  ),
                ),
                const Positioned.fill(
                  child: IgnorePointer(child: CustomPaint(painter: _Circulo())),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final controles = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(tr('En la app se ve el círculo. Los informes usan el cuadrado completo.')),
        const SizedBox(height: 8),
        if (_maximo > 1)
          ValueListenableBuilder(
            valueListenable: _vista,
            builder: (_, m, _) => Row(
              children: [
                ExcludeSemantics(child: Text(tr('Acercar'))),
                Expanded(
                  child: Slider(
                    label: tr('Acercar'),
                    min: 1,
                    max: _maximo,
                    value: m.getMaxScaleOnAxis().clamp(1, _maximo),
                    semanticFormatterCallback: (v) =>
                        '${tr('Acercar')}, ${((v - 1) / (_maximo - 1) * 100).round()} %',
                    onChanged: _ocupado ? null : _acercar,
                  ),
                ),
              ],
            ),
          )
        else
          Text(
            tr('No se puede acercar: la imagen tiene el tamaño mínimo.'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
      ],
    );
    return Scaffold(
      appBar: AppBar(title: Text(tr('Encuadrar el logo'))),
      body: Column(
        children: [
          Expanded(
            child: Padding(
              padding: margen(context, arriba: 8, abajo: 12),
              child: LayoutBuilder(
                builder: (_, c) {
                  // La imagen no va en una lista: al moverla, la lista se desplazaría.
                  final acostada = c.maxWidth > c.maxHeight;
                  final partes = [
                    Expanded(flex: 3, child: SizedBox.expand(child: marco)),
                    const SizedBox.square(dimension: 16),
                    if (acostada)
                      Expanded(flex: 2, child: Center(child: SingleChildScrollView(child: controles)))
                    else
                      ConstrainedBox(
                        constraints: BoxConstraints(maxHeight: c.maxHeight * 0.45),
                        child: SingleChildScrollView(child: controles),
                      ),
                  ];
                  return acostada ? Row(children: partes) : Column(children: partes);
                },
              ),
            ),
          ),
          PieAccion(
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _ocupado ? null : _aceptar,
                child: Text(tr('Usar esta imagen')),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Oscurece lo que queda fuera del círculo.
class _Circulo extends CustomPainter {
  const _Circulo();
  @override
  void paint(Canvas canvas, Size size) {
    final todo = Offset.zero & size;
    canvas
      ..drawPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(todo)
          ..addOval(todo),
        Paint()..color = const Color(0x8A000000),
      )
      ..drawOval(
        todo.deflate(1),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = Colors.white,
      );
  }

  @override
  bool shouldRepaint(_Circulo anterior) => false;
}
