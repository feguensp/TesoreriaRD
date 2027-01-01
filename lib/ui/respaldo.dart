import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../almacen.dart';
import '../formato.dart';
import '../modelos.dart';
import 'comunes.dart';

Future<void> _restaurarDesde(BuildContext context, List<int> bytes) async {
  final Datos nuevos;
  try {
    nuevos = Almacen.leerRespaldo(bytes);
  } catch (e) {
    aviso(context, 'No se pudo leer el respaldo: $e');
    return;
  }
  var ingresos = 0;
  var egresos = 0;
  for (final l in nuevos.libros.values) {
    ingresos += l.ingresos.length;
    egresos += l.egresos.length;
  }
  final si = await confirmar(
      context,
      'Restaurar respaldo',
      '${nuevos.iglesia}\nAños: ${nuevos.libros.keys.join(', ')}\n'
          'Ingresos: $ingresos   Egresos: $egresos\n\n'
          'Los datos actuales serán reemplazados.',
      boton: 'Restaurar');
  if (!si) return;
  await almacen.restaurar(nuevos);
  if (context.mounted) aviso(context, 'Datos restaurados');
}

Future<void> restaurarDeArchivo(BuildContext context) async {
  try {
    final archivo = await FilePicker.pickFile();
    if (archivo == null) return;
    final bytes = await archivo.readAsBytes();
    if (context.mounted) await _restaurarDesde(context, bytes);
  } catch (e) {
    if (context.mounted) aviso(context, 'No se pudo abrir el archivo: $e');
  }
}

class PantallaRespaldo extends StatefulWidget {
  const PantallaRespaldo({super.key});
  @override
  State<PantallaRespaldo> createState() => _PantallaRespaldoState();
}

class _PantallaRespaldoState extends State<PantallaRespaldo> {
  late Future<List<File>> _copias = almacen.copias();

  @override
  Widget build(BuildContext context) {
    final ultimo = almacen.listo ? almacen.datos.ultimoRespaldo : null;
    return Scaffold(
      appBar: AppBar(title: const Text('Respaldo y restauración')),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          const Text(
              'Guarde el respaldo fuera de la app (Descargas, Drive o WhatsApp). '
              'Si desinstala la app, solo ese archivo permite recuperar los datos.'),
          const SizedBox(height: 8),
          Text('Último respaldo: ${ultimo == null ? 'nunca' : fechaCorta(ultimo)}'),
          const SizedBox(height: 12),
          FilledButton.icon(
            icon: const Icon(Icons.backup),
            label: const Text('Crear respaldo'),
            onPressed: () async {
              final hecho = await entregarArchivo(
                  context, almacen.nombreRespaldo(), almacen.bytesRespaldo(), mimeJson);
              if (hecho) {
                await almacen.marcarRespaldo();
                if (mounted) setState(() {});
              }
            },
          ),
          OutlinedButton.icon(
            icon: const Icon(Icons.restore),
            label: const Text('Restaurar desde un archivo'),
            onPressed: () async {
              await restaurarDeArchivo(context);
              if (mounted) {
                setState(() {
                  _copias = almacen.copias();
                });
              }
            },
          ),
          const ListTile(
              title: Text('Copias automáticas en el teléfono'),
              subtitle: Text('Sirven para deshacer errores. Se borran al desinstalar.')),
          FutureBuilder<List<File>>(
            future: _copias,
            builder: (context, s) => Column(
              children: [
                for (final f in s.data ?? const <File>[])
                  ListTile(
                    leading: const Icon(Icons.history),
                    title: Text(f.uri.pathSegments.last.replaceAll('.json', '')),
                    onTap: () async {
                      final bytes = await f.readAsBytes();
                      if (context.mounted) await _restaurarDesde(context, bytes);
                    },
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Se muestra si el archivo de datos no se puede leer.
class PantallaRecuperacion extends StatefulWidget {
  const PantallaRecuperacion({super.key});
  @override
  State<PantallaRecuperacion> createState() => _PantallaRecuperacionState();
}

class _PantallaRecuperacionState extends State<PantallaRecuperacion> {
  late final Future<List<CopiaRecuperable>> _copias = almacen.recuperables();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('No se pudieron leer los datos')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('El archivo de datos no se ha modificado. Elija una copia del '
              'teléfono, restaure un respaldo o vuelva a intentar.'),
          const SizedBox(height: 8),
          Text(almacen.errorCarga ?? ''),
          const SizedBox(height: 16),
          FutureBuilder<List<CopiaRecuperable>>(
            future: _copias,
            builder: (context, s) {
              final lista = s.data;
              if (lista == null) {
                return s.hasError
                    ? const Text('No se pudieron revisar las copias.')
                    : const LinearProgressIndicator();
              }
              if (lista.isEmpty) return const Text('No hay copias legibles en el teléfono.');
              return Column(
                children: [
                  for (final c in lista)
                    ListTile(
                      leading: const Icon(Icons.history),
                      title: Text(c.nombre),
                      subtitle: Text(
                          'Ingresos: ${c.datos.libro.ingresos.length}   Egresos: ${c.datos.libro.egresos.length}'),
                      onTap: () => _restaurarDesde(context, c.bytes),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          FilledButton(
              onPressed: () => restaurarDeArchivo(context),
              child: const Text('Restaurar un respaldo')),
          OutlinedButton(onPressed: almacen.cargar, child: const Text('Reintentar')),
        ],
      ),
    );
  }
}
