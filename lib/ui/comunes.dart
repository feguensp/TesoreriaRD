import 'dart:io';
import 'dart:typed_data';

// ignore: unnecessary_import
import 'package:cross_file/cross_file.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../almacen.dart';
import '../formato.dart';
import '../modelos.dart';

const mimePdf = 'application/pdf';
const mimeExcel = 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
const mimeJson = 'application/json';

void aviso(BuildContext context, String texto) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(texto)));
}

Future<String?> pedirMotivo(BuildContext context){
  var texto='';
  return showDialog<String>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,actualizar)=>AlertDialog(
    title:const Text('Motivo de anulación'),
    content:TextField(autofocus:true,onChanged:(v)=>actualizar(()=>texto=v.trim())),
    actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Cancelar')),FilledButton(onPressed:texto.isEmpty?null:()=>Navigator.pop(ctx,texto),child:const Text('Anular'))]
  )));
}

Future<bool> confirmar(BuildContext context, String titulo, String texto,
    {String boton = 'Eliminar'}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(titulo),
      scrollable: true,
      content: Text(texto),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(boton)),
      ],
    ),
  );
  return r == true;
}

/// Ofrece compartir o guardar un archivo. Devuelve true si se entregó.
Future<bool> entregarArchivo(
    BuildContext context, String nombre, Uint8List bytes, String mime) async {
  if (almacen.listo && !almacen.autorizado) {aviso(context,'Solo tesorería puede exportar archivos');return false;}
  final accion = await showModalBottomSheet<String>(
    context: context,
    builder: (c) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(title: Text(nombre, style: const TextStyle(fontWeight: FontWeight.bold))),
          ListTile(
            leading: const Icon(Icons.share),
            title: const Text('Compartir (WhatsApp, correo, Drive...)'),
            onTap: () => Navigator.pop(c, 'compartir'),
          ),
          ListTile(
            leading: const Icon(Icons.save_alt),
            title: const Text('Guardar en el teléfono'),
            onTap: () => Navigator.pop(c, 'guardar'),
          ),
        ],
      ),
    ),
  );
  if (accion == null) return false;
  try {
    if (accion == 'guardar') {
      final destino = await FilePicker.saveFile(fileName: nombre, bytes: bytes);
      if (destino == null) return false;
      if (context.mounted) aviso(context, 'Archivo guardado');
      return true;
    }
    final dir = await getTemporaryDirectory();
    final archivo = File('${dir.path}/$nombre');
    await archivo.writeAsBytes(bytes, flush: true);
    final resultado = await SharePlus.instance
        .share(ShareParams(files: [XFile(archivo.path, mimeType: mime)], subject: nombre));
    return resultado.status != ShareResultStatus.dismissed;
  } catch (e) {
    if (context.mounted) aviso(context, 'No se pudo entregar el archivo: $e');
    return false;
  }
}

Future<void> generarPdf(
    BuildContext context, String nombre, Future<Uint8List> Function() crear) async {
  try {
    final bytes = await crear();
    if (context.mounted) await entregarArchivo(context, nombre, bytes, mimePdf);
  } catch (e) {
    if (context.mounted) aviso(context, 'No se pudo generar el informe: $e');
  }
}

class SelectorMes extends StatelessWidget {
  SelectorMes({super.key});
  @override
  Widget build(BuildContext context) {
    return DropdownButton<int>(
      value: almacen.mes,
      underline: const SizedBox.shrink(),
      items: [
        for (var m = 1; m <= 12; m++)
          DropdownMenuItem(value: m, child: Text(periodo(m, almacen.datos.activo))),
      ],
      onChanged: (m) {
        if (m != null) almacen.cambiarMes(m);
      },
    );
  }
}

class Selector extends StatelessWidget {
  const Selector({
    super.key,
    required this.etiqueta,
    required this.valor,
    required this.opciones,
    required this.alCambiar,
  });
  final String etiqueta;
  final String valor;
  final Map<String, String> opciones;
  final ValueChanged<String>? alCambiar;

  @override
  Widget build(BuildContext context) {
    final cambiar = alCambiar;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: DropdownButtonFormField<String>(
        key: ValueKey('$etiqueta:$valor'),
        initialValue: opciones.containsKey(valor) ? valor : null,
        isExpanded: true,
        decoration: InputDecoration(labelText: etiqueta, border: const OutlineInputBorder()),
        items: [
          for (final o in opciones.entries)
            DropdownMenuItem(value: o.key, child: Text(o.value, overflow: TextOverflow.ellipsis)),
        ],
        onChanged: cambiar == null
            ? null
            : (v) {
                if (v != null) cambiar(v);
              },
      ),
    );
  }
}

class Campo extends StatelessWidget {
  const Campo(this.etiqueta, this.control,
      {super.key, this.numero = false, this.alCambiar});
  final String etiqueta;
  final TextEditingController control;
  final bool numero;
  final ValueChanged<String>? alCambiar;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: control,
        keyboardType: numero
            ? const TextInputType.numberWithOptions(decimal: true, signed: true)
            : TextInputType.text,
        textCapitalization: TextCapitalization.sentences,
        onChanged: alCambiar,
        decoration: InputDecoration(labelText: etiqueta, border: const OutlineInputBorder()),
      ),
    );
  }
}

class CampoFecha extends StatelessWidget {
  const CampoFecha({
    super.key,
    required this.etiqueta,
    required this.valor,
    required this.alCambiar,
    this.opcional = false,
  });
  final String etiqueta;
  final DateTime? valor;
  final ValueChanged<DateTime?> alCambiar;
  final bool opcional;

  @override
  Widget build(BuildContext context) {
    final v = valor;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: () async {
          final elegido = await elegirFecha(context, v, permiteSiguiente: opcional);
          if (elegido != null) alCambiar(elegido);
        },
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: etiqueta,
            border: const OutlineInputBorder(),
            suffixIcon: opcional && v != null
                ? IconButton(icon: const Icon(Icons.clear), onPressed: () => alCambiar(null))
                : const Icon(Icons.calendar_today),
          ),
          child: Text(v == null ? 'Sin fecha' : fechaCorta(v)),
        ),
      ),
    );
  }
}

/// Fecha dentro del año activo (las fechas de banco pueden pasar al siguiente).
Future<DateTime?> elegirFecha(BuildContext context, DateTime? actual,
    {bool permiteSiguiente = false}) {
  final anio = almacen.datos.activo;
  final primera = DateTime(anio, 1, 1);
  final ultima = DateTime(permiteSiguiente ? anio + 1 : anio, 12, 31);
  var inicial = actual ?? fechaPorDefecto();
  if (inicial.isBefore(primera)) inicial = primera;
  if (inicial.isAfter(ultima)) inicial = ultima;
  return showDatePicker(
      context: context, initialDate: inicial, firstDate: primera, lastDate: ultima);
}

DateTime fechaPorDefecto() {
  final h = DateTime.now();
  final anio = almacen.datos.activo;
  if (h.year < anio) return DateTime(anio, 1, 1);
  if (h.year > anio) return DateTime(anio, 12, 31);
  return DateTime(h.year, h.month, h.day);
}

class Dato extends StatelessWidget {
  const Dato(this.titulo, this.valor, {super.key, this.color, this.nota});
  final String titulo;
  final String valor;
  final Color? color;
  final String? nota;

  @override
  Widget build(BuildContext context) {
    final n = nota;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(titulo, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(valor,
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: color)),
            ),
            if (n != null) Text(n, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}

/// Tarjetas en dos columnas.
class Rejilla extends StatelessWidget {
  const Rejilla(this.hijos, {super.key});
  final List<Widget> hijos;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final ancho = c.maxWidth / 2;
        return Wrap(children: [for (final h in hijos) SizedBox(width: ancho, child: h)]);
      },
    );
  }
}

/// Gráfico de barras horizontales.
class Barras extends StatelessWidget {
  const Barras(this.titulo, this.valores, {super.key});
  final String titulo;
  final List<MapEntry<String, int>> valores;

  @override
  Widget build(BuildContext context) {
    var mayor = 1;
    for (final v in valores) {
      if (v.value.abs() > mayor) mayor = v.value.abs();
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(titulo, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            if (valores.isEmpty) const Text('Sin datos'),
            for (final v in valores) ...[
              Row(
                children: [
                  Expanded(child: Text(v.key, overflow: TextOverflow.ellipsis)),
                  Text(rd(v.value)),
                ],
              ),
              const SizedBox(height: 2),
              LinearProgressIndicator(
                value: v.value.abs() / mayor,
                minHeight: 8,
                color: v.value < 0 ? Theme.of(context).colorScheme.error : null,
              ),
              const SizedBox(height: 8),
            ],
          ],
        ),
      ),
    );
  }
}

Map<String, String> opcionesCuentas(Libro l) => {for (final c in l.cuentas) c.id: c.nombre};
Map<String, String> opcionesDeptos(Libro l) => {for (final c in l.departamentos) c.id: c.nombre};
Map<String, String> opcionesConceptos(Libro l) => {for (final c in l.conceptos) c.id: c.nombre};
Map<String, String> opcionesCategorias(Libro l) => {for (final c in l.categorias) c.id: c.nombre};
const Map<String, String> opcionesMetodos = {
  'Efectivo': 'Efectivo',
  'Cheque': 'Cheque',
  'Transferencia': 'Transferencia',
  'Depósito': 'Depósito',
  'Tarjeta débito': 'Tarjeta débito',
};
