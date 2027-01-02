// Icono y color de las categorías de gasto, y color de los conceptos de ingreso.
// En el libro se guarda el nombre de la clave. Vacío o desconocido: el que propone la app.
import 'package:flutter/material.dart';

import '../idioma.dart';
import '../modelos.dart';
import 'comunes.dart';
import 'iconos.dart';

/// Tonos para fondo claro y oscuro. El orden separa los que se confunden con daltonismo, y los dos
/// juegos se comprobaron sobre el color de las tarjetas. En claro, cuatro tonos no llegan a 3:1:
/// por eso cada barra y cada fila llevan también el nombre.
const _tonos = <String, (Color, Color)>{
  'azul': (Color(0xFF257DE0), Color(0xFF338CED)),
  'naranja': (Color(0xFFF47230), Color(0xFFE76624)),
  'turquesa': (Color(0xFF00B894), Color(0xFF00A888)),
  'amarillo': (Color(0xFFF2A600), Color(0xFFD28E05)),
  'rosa': (Color(0xFFEE7FAC), Color(0xFFE24D8B)),
  'verde': (Color(0xFF008A17), Color(0xFF0AAC23)),
  'violeta': (Color(0xFF6A4CE2), Color(0xFF9887EF)),
  'rojo': (Color(0xFFEC4647), Color(0xFFEB6263)),
  'celeste': (Color(0xFF0A9FC4), Color(0xFF26A9C9)),
  'marron': (Color(0xFF96541F), Color(0xFFB8733A)),
  'fucsia': (Color(0xFFB02A9A), Color(0xFFC95BB8)),
  'lima': (Color(0xFF7D9B00), Color(0xFF8FA81E)),
};

Map<String, String> nombresDeColor() => {
  'azul': tr('Azul'),
  'naranja': tr('Naranja'),
  'turquesa': tr('Turquesa'),
  'amarillo': tr('Amarillo'),
  'rosa': tr('Rosa'),
  'verde': tr('Verde'),
  'violeta': tr('Violeta'),
  'rojo': tr('Rojo'),
  'celeste': tr('Celeste'),
  'marron': tr('Marrón'),
  'fucsia': tr('Fucsia'),
  'lima': tr('Lima'),
};

/// Iconos que se pueden elegir, con el nombre que lee el lector de pantalla.
Map<String, (Dibujo, String)> iconosDeCategoria() => {
  'rayo': (Iconos.rayo, tr('Electricidad')),
  'gota': (Iconos.gota, tr('Agua')),
  'wifi': (Iconos.wifi, tr('Internet')),
  'herramienta': (Iconos.herramienta, tr('Reparaciones')),
  'limpieza': (Iconos.limpieza, tr('Limpieza')),
  'lapiz': (Iconos.lapiz, tr('Papelería')),
  'megafono': (Iconos.megafono, tr('Anuncios')),
  'corazon': (Iconos.corazon, tr('Ayuda')),
  'carro': (Iconos.carro, tr('Transporte')),
  'comida': (Iconos.comida, tr('Comida')),
  'silla': (Iconos.silla, tr('Muebles')),
  'ladrillos': (Iconos.ladrillos, tr('Construcción')),
  'carpa': (Iconos.carpa, tr('Campamento')),
  'microfono': (Iconos.microfono, tr('Micrófono')),
  'llave': (Iconos.llave, tr('Llave')),
  'banco': (Iconos.banco, tr('Banco')),
  'escudo': (Iconos.escudo, tr('Seguro')),
  'musica': (Iconos.musica, tr('Música')),
  'iglesia': (Iconos.iglesia, tr('Iglesia')),
  'personas': (Iconos.departamentos, tr('Personas')),
  'remesa': (Iconos.remesa, tr('Remesa')),
  'libro': (Iconos.libroAbierto, tr('Libros')),
  'regalo': (Iconos.regalo, tr('Regalo')),
  'computadora': (Iconos.computadora, tr('Computadora')),
  'telefono': (Iconos.telefono, tr('Celular')),
  'camara': (Iconos.camara, tr('Cámara')),
  'altavoz': (Iconos.altavoz, tr('Sonido')),
  'autobus': (Iconos.autobus, tr('Autobús')),
  'avion': (Iconos.avion, tr('Avión')),
  'salud': (Iconos.salud, tr('Salud')),
  'birrete': (Iconos.birrete, tr('Estudios')),
  'planta': (Iconos.planta, tr('Plantas')),
  'casa': (Iconos.casa, tr('Casa')),
  'camisa': (Iconos.camisa, tr('Ropa')),
  'balon': (Iconos.balon, tr('Deporte')),
  'impresora': (Iconos.impresora, tr('Impresora')),
  'bombilla': (Iconos.bombilla, tr('Bombilla')),
  'pintura': (Iconos.pintura, tr('Pintura')),
  'basura': (Iconos.eliminar, tr('Basura')),
  'calendario': (Iconos.fecha, tr('Calendario')),
  'documento': (Iconos.informes, tr('Documento')),
  'etiqueta': (Iconos.categoria, tr('Etiqueta')),
};

/// Lo que traen las categorías de fábrica.
const _categorias = <String, (String, String)>{
  idRemesa: ('remesa', 'amarillo'),
  'cat0': ('rayo', 'amarillo'),
  'cat1': ('gota', 'azul'),
  'cat2': ('wifi', 'violeta'),
  'cat3': ('herramienta', 'naranja'),
  'cat4': ('limpieza', 'turquesa'),
  'cat5': ('lapiz', 'rosa'),
  'cat6': ('megafono', 'rojo'),
  'cat7': ('corazon', 'rosa'),
  'cat8': ('carro', 'verde'),
  'cat9': ('comida', 'naranja'),
  'cat10': ('silla', 'violeta'),
  'cat11': ('ladrillos', 'rojo'),
  'cat12': ('carpa', 'verde'),
  'cat13': ('microfono', 'azul'),
  'cat14': ('llave', 'turquesa'),
  'cat15': ('banco', 'azul'),
  'cat16': ('etiqueta', 'violeta'),
  'cat17': ('escudo', 'verde'),
  'cat18': ('documento', 'marron'),
};

const _conceptos = <String, String>{
  idDiezmo: 'azul',
  'ofrenda': 'naranja',
  'gratitud': 'turquesa',
  'inversion': 'amarillo',
  'especial': 'rosa',
  idProTemplo: 'rojo',
  idDesignada: 'violeta',
  'social': 'verde',
};

/// Lo propio recibe siempre el mismo color, que sale de su identificador.
String _colorDe(String id) {
  final suma = id.codeUnits.fold(0, (a, c) => (a * 31 + c) & 0x3fffffff);
  return _tonos.keys.elementAt(suma % _tonos.length);
}

String iconoSugerido(String categoriaId) => _categorias[categoriaId]?.$1 ?? 'etiqueta';
String colorDeCategoria(String id) => _categorias[id]?.$2 ?? _colorDe(id);
String colorDeConcepto(String id) => _conceptos[id] ?? _colorDe(id);

String _valido(String color, String sugerido) => _tonos.containsKey(color) ? color : sugerido;

/// Clave del icono o del color en uso.
String claveIcono(Categoria c) =>
    iconosDeCategoria().containsKey(c.icono) ? c.icono : iconoSugerido(c.id);
String claveColor(Categoria c) => _valido(c.color, colorDeCategoria(c.id));
String claveColorConcepto(Concepto c) => _valido(c.color, colorDeConcepto(c.id));

/// Relleno de barras y muestras.
Color tono(BuildContext context, String clave) {
  final (claro, oscuro) = _tonos[clave] ?? _tonos.values.first;
  return Theme.of(context).brightness == Brightness.dark ? oscuro : claro;
}

/// El mismo color acercado al del texto, para que un trazo fino se distinga del fondo.
Color trazo(BuildContext context, String clave) =>
    Color.lerp(tono(context, clave), Theme.of(context).colorScheme.onSurface, 0.35)!;

Dibujo dibujoDe(Categoria? c) =>
    c == null ? Iconos.categoria : iconosDeCategoria()[claveIcono(c)]!.$1;

Color? trazoDe(BuildContext context, Categoria? c) =>
    c == null ? null : trazo(context, claveColor(c));

/// Cuadro de color que acompaña a un nombre.
class Muestra extends StatelessWidget {
  const Muestra(this.color, {super.key, this.lado = 11});
  final Color color;
  final double lado;
  @override
  Widget build(BuildContext context) => Container(
    width: lado,
    height: lado,
    decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
  );
}

class _Opcion extends StatelessWidget {
  const _Opcion(this.nombre, this.elegida, this.alTocar, this.hijo);
  final String nombre;
  final bool elegida;
  final VoidCallback alTocar;
  final Widget hijo;
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: elegida,
    label: nombre,
    excludeSemantics: true,
    onTap: alTocar,
    child: Tooltip(
      message: nombre,
      child: InkWell(
        onTap: alTocar,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          width: 48,
          height: 48,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: elegida ? Theme.of(context).colorScheme.onSurface : Colors.transparent,
              width: 2,
            ),
          ),
          child: hijo,
        ),
      ),
    ),
  );
}

class SelectorColor extends StatelessWidget {
  const SelectorColor(this.valor, this.alCambiar, {super.key});
  final String valor;
  final ValueChanged<String> alCambiar;
  @override
  Widget build(BuildContext context) => Etiquetado(
    tr('Color'),
    Wrap(
      children: [
        for (final MapEntry(key: clave, value: nombre) in nombresDeColor().entries)
          _Opcion(
            nombre,
            clave == valor,
            () => alCambiar(clave),
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(color: tono(context, clave), shape: BoxShape.circle),
              child: clave == valor
                  ? const Icono(Iconos.listo, tamano: 20, color: Colors.black)
                  : null,
            ),
          ),
      ],
    ),
  );
}

class SelectorIcono extends StatelessWidget {
  const SelectorIcono(this.valor, this.color, this.alCambiar, {super.key});
  final String valor;
  final String color;
  final ValueChanged<String> alCambiar;
  @override
  Widget build(BuildContext context) => Etiquetado(
    tr('Icono'),
    Wrap(
      children: [
        for (final MapEntry(key: clave, value: (dibujo, nombre)) in iconosDeCategoria().entries)
          _Opcion(
            nombre,
            clave == valor,
            () => alCambiar(clave),
            Icono(dibujo, color: clave == valor ? trazo(context, color) : null),
          ),
      ],
    ),
  );
}
