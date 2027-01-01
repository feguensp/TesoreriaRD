// Prepara la imagen de la iglesia para la app y los informes.
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'gestion.dart';

const ladoMinimoLogo = 400;
const _lado = 600;

/// Recorta la imagen a un cuadrado, la reduce y la devuelve en PNG sobre fondo blanco.
Future<({Uint8List bytes, bool recortada})> prepararLogo(Uint8List original) async {
  final ui.ImmutableBuffer datos;
  final ui.ImageDescriptor descriptor;
  try {
    datos = await ui.ImmutableBuffer.fromUint8List(original);
    descriptor = await ui.ImageDescriptor.encoded(datos);
  } catch (_) {
    throw StateError('No se pudo leer la imagen. Use un archivo JPG o PNG');
  }
  ui.Image? imagen, cuadrada;
  try {
    final ancho = descriptor.width, alto = descriptor.height;
    exigir(
      ancho >= ladoMinimoLogo && alto >= ladoMinimoLogo,
      'La imagen mide $ancho × $alto. Use una de $ladoMinimoLogo × $ladoMinimoLogo píxeles o más',
    );
    final menor = ancho < alto ? ancho : alto;
    final destino = menor < _lado ? menor : _lado;
    // Se decodifica ya reducida: una foto grande no llena la memoria.
    final codec = await descriptor.instantiateCodec(
      targetWidth: (ancho * destino / menor).round(),
      targetHeight: (alto * destino / menor).round(),
    );
    imagen = (await codec.getNextFrame()).image;
    codec.dispose();
    final grabador = ui.PictureRecorder();
    final marco = ui.Rect.fromLTWH(0, 0, destino.toDouble(), destino.toDouble());
    ui.Canvas(grabador)
      ..drawRect(marco, ui.Paint()..color = const ui.Color(0xFFFFFFFF))
      ..drawImage(
        imagen,
        ui.Offset((destino - imagen.width) / 2, (destino - imagen.height) / 2),
        ui.Paint(),
      );
    final dibujo = grabador.endRecording();
    cuadrada = await dibujo.toImage(destino, destino);
    dibujo.dispose();
    final png = await cuadrada.toByteData(format: ui.ImageByteFormat.png);
    return (bytes: png!.buffer.asUint8List(), recortada: ancho != alto);
  } finally {
    imagen?.dispose();
    cuadrada?.dispose();
    descriptor.dispose();
    datos.dispose();
  }
}
