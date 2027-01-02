// Prepara la imagen de la iglesia para la app y los informes.
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'gestion.dart';
import 'idioma.dart';

const ladoMinimoLogo = 400;
const _lado = 600;
const _largoMaximo = 2600;

/// Lee la imagen elegida. Quien la recibe debe liberarla.
Future<ui.Image> abrirLogo(Uint8List original) async {
  ui.ImmutableBuffer? datos;
  ui.ImageDescriptor? descriptor;
  try {
    try {
      datos = await ui.ImmutableBuffer.fromUint8List(original);
      descriptor = await ui.ImageDescriptor.encoded(datos);
    } catch (_) {
      throw StateError(tr('No se pudo leer la imagen. Use un archivo JPG o PNG'));
    }
    final ancho = descriptor.width, alto = descriptor.height;
    exigir(
      ancho >= ladoMinimoLogo && alto >= ladoMinimoLogo,
      tr('La imagen mide {0} × {1}. Use una de {2} × {3} píxeles o más', [ancho, alto, ladoMinimoLogo, ladoMinimoLogo]),
    );
    // Se decodifica ya reducida: una foto grande no llena la memoria.
    final escala = min(1.0, max(ladoMinimoLogo / min(ancho, alto), _largoMaximo / max(ancho, alto)));
    final codec = await descriptor.instantiateCodec(
      targetWidth: (ancho * escala).round(),
      targetHeight: (alto * escala).round(),
    );
    try {
      return (await codec.getNextFrame()).image;
    } finally {
      codec.dispose();
    }
  } finally {
    descriptor?.dispose();
    datos?.dispose();
  }
}

/// Saca de la imagen un cuadrado de 400 a 600 píxeles, en PNG sobre fondo blanco.
/// La zona se ajusta para que no se salga de la imagen ni baje del mínimo.
Future<Uint8List> recortarLogo(ui.Image imagen, ui.Rect zona) async {
  final lado = zona.width.clamp(ladoMinimoLogo, min(imagen.width, imagen.height)).toDouble();
  final origen = ui.Rect.fromLTWH(
    zona.left.clamp(0, imagen.width - lado),
    zona.top.clamp(0, imagen.height - lado),
    lado,
    lado,
  );
  final destino = min(lado.round(), _lado);
  final marco = ui.Rect.fromLTWH(0, 0, destino.toDouble(), destino.toDouble());
  final grabador = ui.PictureRecorder();
  ui.Canvas(grabador)
    ..drawRect(marco, ui.Paint()..color = const ui.Color(0xFFFFFFFF))
    ..drawImageRect(
      imagen,
      origen,
      marco,
      ui.Paint()..filterQuality = ui.FilterQuality.medium,
    );
  final dibujo = grabador.endRecording();
  ui.Image? cuadrada;
  try {
    cuadrada = await dibujo.toImage(destino, destino);
    final png = await cuadrada.toByteData(format: ui.ImageByteFormat.png);
    return png!.buffer.asUint8List();
  } finally {
    dibujo.dispose();
    cuadrada?.dispose();
  }
}
