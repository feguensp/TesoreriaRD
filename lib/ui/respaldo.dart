import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../almacen.dart';
import '../formato.dart';
import '../gestion.dart';
import '../idioma.dart';
import '../modelos.dart';
import '../permisos.dart';
import '../respaldo_seguro.dart';
import 'adaptable.dart';
import 'comunes.dart';
import 'iconos.dart';

Future<String?> _clave(BuildContext context, {required bool crear}) {
  var clave = '';
  var repetida = '';
  var visible = false;
  return showDialog<String>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, actualizar) {
        Widget campo(String etiqueta, ValueChanged<String> alCambiar, {String? error, Widget? ojo}) =>
            Etiquetado(
              etiqueta,
              TextField(
                contextMenuBuilder: menuDeTexto,
                magnifierConfiguration: lupa(context),
                obscureText: !visible,
                enableSuggestions: false,
                autocorrect: false,
                style: Theme.of(ctx).textTheme.bodyLarge,
                decoration: InputDecoration(errorText: error, errorMaxLines: 3, suffixIcon: ojo),
                onChanged: (v) => actualizar(() => alCambiar(v)),
              ),
            );
        final corta = clave.trim().length < 12;
        return AlertDialog(
          scrollable: true,
          title: Text(crear ? tr('Proteger respaldo') : tr('Abrir respaldo')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (crear) ...[
                Text(tr('Use al menos 12 caracteres. Guarde la clave aparte. Sin ella no podrá recuperar el archivo.')),
                const SizedBox(height: 16),
              ],
              campo(
                tr('Clave'),
                (v) => clave = v,
                ojo: IconButton(
                  tooltip: visible ? tr('Ocultar la clave') : tr('Ver la clave'),
                  icon: Icono(visible ? Iconos.ocultar : Iconos.ver),
                  onPressed: () => actualizar(() => visible = !visible),
                ),
              ),
              if (crear)
                campo(
                  tr('Repita la clave'),
                  (v) => repetida = v,
                  // Mientras lo escrito va coincidiendo no se avisa.
                  error: clave.startsWith(repetida) ? null : tr('Las claves no coinciden'),
                ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('Cancelar'))),
            FilledButton(
              onPressed: clave.isEmpty || (crear && (corta || clave != repetida))
                  ? null
                  : () => Navigator.pop(ctx, clave),
              child: Text(tr('Continuar')),
            ),
          ],
        );
      },
    ),
  );
}

Future<void> _restaurarDesde(BuildContext context, List<int> bytes) async {
  final Datos nuevos;
  try {
    if (protegido(bytes)) {
      final clave = await _clave(context, crear:false);
      if (clave == null) return;
      bytes = await abrirProtegido(bytes,clave);
    }
    nuevos = Almacen.leerRespaldo(bytes);
  } catch (e) {
    if (context.mounted) aviso(context, e is FormatException ? e.message : tr('Clave incorrecta o respaldo dañado'));
    return;
  }
  if (!context.mounted) return;
  var ingresos = 0;
  var egresos = 0;
  for (final l in nuevos.libros.values) {
    ingresos += l.ingresos.length;
    egresos += l.egresos.length;
  }
  final si = await confirmar(
      context,
      tr('Restaurar respaldo'),
      tr('{0}\nAños: {1}\n'
          'Ingresos: {2}   Egresos: {3}', [nuevos.iglesia, nuevos.libros.keys.join(', '), ingresos, egresos]) +
          (almacen.nuevo ? '' : '\n\n${tr('Los datos actuales serán reemplazados.')}'),
      boton: tr('Restaurar'));
  if (!si) return;
  try {
    await almacen.restaurar(nuevos);
  } catch (e) {
    if (context.mounted) aviso(context, tr('No se restauró el respaldo: {0}', [e]));
    return;
  }
  if (context.mounted) {
    aviso(context, tr('Datos restaurados'));
    if (!almacen.puede(Permiso.ver)) Navigator.popUntil(context,(route)=>route.isFirst);
  }
}

Future<void> restaurarDeArchivo(BuildContext context) async {
  try {
    final archivo = await elegirArchivo(maximo: 500000000);
    if (archivo != null && context.mounted) await _restaurarDesde(context, archivo.bytes);
  } catch (e) {
    if (context.mounted) aviso(context, tr('No se pudo abrir el archivo: {0}', [mensajeError(e)]));
  }
}

/// Pide la clave, cifra y entrega el archivo.
Future<void> crearRespaldo(BuildContext context, {void Function(bool)? alCifrar}) async {
  final clave = await _clave(context, crear: true);
  if (clave == null || !context.mounted) return;
  final mensajes = ScaffoldMessenger.of(context);
  if (alCifrar == null) {
    mensajes.showSnackBar(SnackBar(content: Text(tr('Cifrando el respaldo…'))));
  }
  alCifrar?.call(true);
  final Uint8List cifrado;
  final int faltan;
  try {
    final copia = await almacen.prepararRespaldo();
    faltan = copia.faltan;
    cifrado = await proteger(copia.bytes, clave);
  } catch (_) {
    if (context.mounted) aviso(context, tr('No se pudo cifrar el respaldo'));
    return;
  } finally {
    mensajes.hideCurrentSnackBar();
    alCifrar?.call(false);
  }
  if (!context.mounted) return;
  if (faltan > 0 &&
      !await confirmar(
        context,
        tr('Faltan archivos'),
        tr('{0} soportes o informes no están en este dispositivo y no irán en el respaldo. '
            'Los registros y montos sí están completos.', [faltan]),
        boton: tr('Continuar'),
      )) {
    return;
  }
  if (!context.mounted) return;
  final hecho = await entregarArchivo(context, almacen.nombreRespaldo(), cifrado, mimeBinario);
  if (hecho) await almacen.marcarRespaldo();
}

class PantallaRespaldo extends StatefulWidget {
  const PantallaRespaldo({super.key});
  @override
  State<PantallaRespaldo> createState() => _PantallaRespaldoState();
}

class _PantallaRespaldoState extends State<PantallaRespaldo> {
  bool _cifrando = false;
  late Future<List<File>> _copias = almacen.copias();

  @override
  Widget build(BuildContext context) {
    final ultimo = almacen.listo ? almacen.datos.ultimoRespaldo : null;
    return Scaffold(
      appBar: AppBar(title: Text(tr('Respaldo y restauración'))),
      body: ListView(
        padding: margen(context),
        children: [
          Text(
              tr('Guarde el respaldo fuera de la app (Descargas, Drive o WhatsApp). '
              'Si desinstala la app, solo ese archivo permite recuperar los datos.')),
          const SizedBox(height: 8),
          Text(tr('Último respaldo: {0}', [ultimo == null ? tr('nunca') : fechaCorta(ultimo)])),
          const SizedBox(height: 12),
          FilledButton.icon(
            icon: const Icono(Iconos.respaldo),
            label: Text(_cifrando ? tr('Cifrando…') : tr('Crear respaldo')),
            onPressed: _cifrando ? null : () async {
              await crearRespaldo(context, alCifrar: (v) {
                if (mounted) setState(() => _cifrando = v);
              });
              if (mounted) setState(() {});
            },
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            icon: const Icono(Iconos.restaurar),
            label: Text(tr('Restaurar desde un archivo')),
            onPressed: () async {
              await restaurarDeArchivo(context);
              if (mounted) {
                setState(() {
                  _copias = almacen.copias();
                });
              }
            },
          ),
          ListTile(
              title: Text(tr('Copias automáticas en el dispositivo')),
              subtitle: Text(tr('Sirven para deshacer errores. Se borran al desinstalar.'))),
          FutureBuilder<List<File>>(
            future: _copias,
            builder: (context, s) => Column(
              children: [
                for (final f in s.data ?? const <File>[])
                  ListTile(
                    leading: const Icono(Iconos.historial),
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
      appBar: AppBar(title: Text(tr('No se pudieron leer los datos'))),
      body: ListView(
        padding: margen(context, arriba: 16, abajo: 16),
        children: [
          Text(tr('El archivo de datos no se ha modificado. Elija una copia del '
              'dispositivo, restaure un respaldo o vuelva a intentar.')),
          const SizedBox(height: 8),
          Text(almacen.errorCarga ?? ''),
          const SizedBox(height: 16),
          FutureBuilder<List<CopiaRecuperable>>(
            future: _copias,
            builder: (context, s) {
              final lista = s.data;
              if (lista == null) {
                return s.hasError
                    ? Text(tr('No se pudieron revisar las copias.'))
                    : const LinearProgressIndicator();
              }
              if (lista.isEmpty) return Text(tr('No hay copias legibles en el dispositivo.'));
              return Column(
                children: [
                  for (final c in lista)
                    ListTile(
                      leading: const Icono(Iconos.historial),
                      title: Text(c.nombre),
                      subtitle: Text(
                          tr('Ingresos: {0}   Egresos: {1}', [c.datos.libro.ingresos.length, c.datos.libro.egresos.length])),
                      onTap: () => _restaurarDesde(context, c.bytes),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          FilledButton(
              onPressed: () => restaurarDeArchivo(context),
              child: Text(tr('Restaurar un respaldo'))),
          OutlinedButton(onPressed: almacen.cargar, child: Text(tr('Reintentar'))),
        ],
      ),
    );
  }
}
