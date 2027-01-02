import 'dart:io';

// ignore: unnecessary_import
import 'package:cross_file/cross_file.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show kTouchSlop;
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../almacen.dart';
import '../bloqueo.dart';
import '../formato.dart';
import '../gestion.dart';
import '../idioma.dart';
import '../permisos.dart';
import '../plataforma.dart';
import '../modelos.dart';
import '../tema.dart';
import 'adaptable.dart';
import 'iconos.dart';

import 'piezas.dart';

export '../tema.dart' show Marca;
export 'navegacion.dart' show abrir;
export 'piezas.dart';

const mimePdf = 'application/pdf';
const mimeExcel = 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
const mimeBinario = 'application/octet-stream';

void aviso(BuildContext context, String texto, {SnackBarAction? accion}) {
  // El pie lleva el botón de guardar: el aviso sale encima para no taparlo.
  var pie = 0.0;
  void buscar(Element e) {
    if (e.widget is PieAccion) {
      pie = e.size?.height ?? 0;
    } else {
      e.visitChildren(buscar);
    }
  }

  (context as Element).visitChildren(buscar);
  // El aviso nuevo sustituye al anterior en vez de esperar su turno.
  ScaffoldMessenger.of(context)
    ..removeCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(texto),
        action: accion,
        // Con un botón, Flutter lo dejaría fijo hasta tocarlo.
        persist: false,
        duration: Duration(seconds: accion == null ? 4 : 7),
        behavior: pie > 0 ? SnackBarBehavior.floating : null,
        margin: pie > 0 ? EdgeInsets.fromLTRB(16, 0, 16, pie + 8) : null,
      ),
    );
}

/// Evita que dos toques seguidos registren dos veces y solo cierra el formulario si se guardó.
mixin GuardarUnaVez<T extends StatefulWidget> on State<T> {
  bool _guardando = false;
  bool get guardando => _guardando;

  Future<void> guardarYCerrar(void Function() accion, {String motivo = ''}) async {
    if (_guardando) return;
    _guardando = true;
    final guardado = await guardarCambio(context, accion, motivo: motivo);
    // Tras guardar sigue bloqueado: la pantalla aún recibe toques mientras se cierra.
    if (!guardado) {
      _guardando = false;
    } else if (mounted) {
      Navigator.pop(context);
    }
  }
}

/// Pide confirmación antes de salir de un formulario con cambios sin guardar.
mixin AvisaAlSalir<T extends StatefulWidget> on State<T> {
  List<Object?>? _iniciales;

  /// Todo lo que la persona puede cambiar en el formulario.
  List<Object?> get valores;
  bool get guardando;

  /// Lo que hay ahora pasa a ser el punto de partida.
  void reiniciarValores() => _iniciales = null;

  /// Envuelve la pantalla. El primer dibujo fija los valores de partida.
  Widget protegido(Widget pantalla) {
    _iniciales ??= valores;
    return PopScope(
      // Siempre false: aquí se decide. Navigator.pop, al guardar, cierra sin preguntar.
      canPop: false,
      onPopInvokedWithResult: (cerrada, _) async {
        if (cerrada || guardando) return;
        if (!listEquals(_iniciales, valores) &&
            !await confirmar(context, tr('¿Salir sin guardar?'), tr('Se perderán los cambios de esta pantalla.'),
                boton: tr('Salir sin guardar'), cancelar: tr('Seguir editando'))) {
          return;
        }
        if (mounted) Navigator.pop(context);
      },
      child: pantalla,
    );
  }
}

/// Guarda y, si falla, explica la causa en la pantalla actual.
Future<bool> guardarCambio(BuildContext context, void Function() accion,
    {String motivo = ''}) async {
  final guardado = await almacen.cambiar(accion, motivo: motivo);
  if (!guardado && context.mounted) aviso(context, almacen.errorGuardado ?? tr('No se guardó'));
  return guardado;
}

/// Avisa de un recibo repetido o de una ofrenda designada sin destino. True si se sigue.
Future<bool> revisarIngreso(
  BuildContext context, {
  String? recibo,
  Set<String> excepto = const {},
  required Iterable<(String concepto, String depto)> lineas,
}) async {
  final l = almacen.libro;
  final repetidos = recibo == null ? const <Ingreso>[] : l.recibosRepetidos(recibo, excepto);
  if (repetidos.isNotEmpty) {
    final otros = {
      for (final i in repetidos)
        '${fechaCorta(i.fecha)}, ${i.aportante.isEmpty ? tr('Anónimo') : i.aportante}, ${rd(i.monto)}',
    };
    final seguir = await confirmar(
      context,
      tr('Recibo repetido'),
      tr('El recibo {0} ya está registrado:\n\n{1}', [recibo, otros.take(5).join('\n')]),
      boton: tr('Guardar de todos modos'),
    );
    if (!seguir || !context.mounted) return false;
  }
  if (lineas.any((x) => l.designadaSinDestino(x.$1, x.$2))) {
    return confirmar(
      context,
      tr('Ofrenda designada sin departamento'),
      tr('Si continúa, este dinero se repartirá por porcentaje entre todos los departamentos. '
          'Para respetar la designación, cancele y elija el departamento.'),
      boton: tr('Repartir por porcentaje'),
    );
  }
  return true;
}

const _carpetaEntregas = 'entregas';

/// Nombre sin rutas: los identificadores pueden venir de un respaldo ajeno.
String nombreSeguro(String nombre) {
  final limpio = nombre
      .replaceAll(RegExp(r'[^A-Za-z0-9ÁÉÍÓÚÜÑáéíóúüñ_.-]'), '_')
      .replaceAll(RegExp(r'^\.+'), '');
  return limpio.isEmpty ? 'archivo' : limpio;
}

/// Borra informes y copias que quedaron en la caché de la app: contienen nombres y montos.
Future<void> limpiarTemporales() async {
  // En otros sistemas la carpeta temporal se comparte con otros programas.
  if (!Platform.isAndroid && !Platform.isIOS) return;
  try {
    final dir = await getTemporaryDirectory();
    for (final nombre in [_carpetaEntregas, 'share_plus']) {
      final carpeta = Directory('${dir.path}/$nombre');
      if (await carpeta.exists()) await carpeta.delete(recursive: true);
    }
    // Las versiones anteriores dejaban los archivos sueltos en la caché.
    await for (final f in dir.list()) {
      if (f is File && RegExp(r'\.(pdf|xlsx|csv|json|jpe?g|png)$').hasMatch(f.path.toLowerCase())) {
        await f.delete();
      }
    }
    await FilePicker.clearTemporaryFiles();
  } catch (_) {
    // Se reintenta al volver a abrir la app.
  }
}

/// En iOS las fotos no están entre los archivos: hay que elegir de dónde sacar la imagen.
Future<FileType?> origenDeImagen(BuildContext context) async {
  if (!esIOS) return FileType.any;
  return showModalBottomSheet<FileType>(
    context: context,
    builder: (hoja) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(tr('Elegir de Fotos')),
              onTap: () => Navigator.pop(hoja, FileType.image),
            ),
            ListTile(
              title: Text(tr('Elegir de Archivos')),
              onTap: () => Navigator.pop(hoja, FileType.any),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Lee un archivo elegido por el usuario y borra la copia temporal del selector.
/// Con [imagenes], en iOS también se puede elegir de Fotos.
Future<({String nombre, Uint8List bytes})?> elegirArchivo({
  required int maximo,
  BuildContext? imagenes,
}) async {
  final tipo = imagenes == null ? FileType.any : await origenDeImagen(imagenes);
  if (tipo == null) return null;
  final f = await bloqueo.alSistema(() => FilePicker.pickFile(type: tipo));
  if (f == null) return null;
  try {
    final tamano = f.lengthSync() ?? await f.length();
    exigir(tamano == null || tamano <= maximo, tr('El archivo supera {0} MB', [maximo ~/ 1000000]));
    return (nombre: f.name, bytes: await f.readAsBytes());
  } finally {
    try {
      await FilePicker.clearTemporaryFiles();
    } catch (_) {}
  }
}

/// PDF o imagen de hasta 3 MB.
Future<({String nombre, Uint8List bytes})?> elegirSoporte(BuildContext context) async {
  final f = await elegirArchivo(maximo: 3000000, imagenes: context);
  if (f == null) return null;
  exigir(f.bytes.isNotEmpty, tr('El archivo está vacío'));
  exigir(
    RegExp(r'\.(pdf|jpe?g|png)$', caseSensitive: false).hasMatch(f.nombre),
    tr('Adjunte un PDF, JPG o PNG'),
  );
  return (nombre: f.nombre.replaceAll(RegExp(r'[^A-Za-z0-9_.-]'), '_'), bytes: f.bytes);
}

Future<String?> pedirMotivo(BuildContext context){
  var texto='';
  return showDialog<String>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,actualizar)=>AlertDialog(
    title:Text(tr('Motivo de anulación')),
    content:TextField(contextMenuBuilder: menuDeTexto, magnifierConfiguration: lupa(context), autofocus:true,onChanged:(v)=>actualizar(()=>texto=v.trim())),
    actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:Text(tr('Cancelar'))),FilledButton(onPressed:texto.isEmpty?null:()=>Navigator.pop(ctx,texto),child:Text(tr('Anular')))]
  )));
}

Future<bool> confirmar(BuildContext context, String titulo, String texto,
    {String? boton, String? cancelar}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(titulo),
      scrollable: true,
      content: Text(texto),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: Text(cancelar ?? tr('Cancelar'))),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(boton ?? tr('Eliminar'))),
      ],
    ),
  );
  return r == true;
}

bool _puedeExportar(BuildContext context) {
  if (!almacen.listo || almacen.puede(Permiso.exportar)) return true;
  aviso(context, tr('Su perfil no puede exportar archivos'));
  return false;
}

/// Ofrece compartir o guardar un archivo. Devuelve true si se entregó.
Future<bool> entregarArchivo(
    BuildContext context, String nombre, Uint8List bytes, String mime) async {
  nombre = nombreSeguro(nombre);
  if (!_puedeExportar(context)) return false;
  final accion = await showModalBottomSheet<String>(
    context: context,
    builder: (c) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(title: Text(nombre, style: const TextStyle(fontWeight: FontWeight.bold))),
          ListTile(
            leading: const Icono(Iconos.compartir),
            title: Text(tr('Compartir (WhatsApp, correo, Drive...)')),
            onTap: () => Navigator.pop(c, 'compartir'),
          ),
          ListTile(
            leading: const Icono(Iconos.guardar),
            title: Text(tr('Guardar en el dispositivo')),
            onTap: () => Navigator.pop(c, 'guardar'),
          ),
        ],
      ),
    ),
  );
  if (accion == null) return false;
  if (!context.mounted) return false;
  return accion == 'guardar'
      ? guardarArchivo(context, nombre, bytes)
      : compartirArchivo(context, nombre, bytes, mime);
}

/// Guarda donde la persona elija. True si se guardó.
Future<bool> guardarArchivo(BuildContext context, String nombre, Uint8List bytes) =>
    _entregar(context, nombre, () async {
      if (await FilePicker.saveFile(fileName: nombreSeguro(nombre), bytes: bytes) == null) {
        return false;
      }
      if (context.mounted) aviso(context, tr('Archivo guardado'));
      return true;
    });

Future<bool> compartirArchivo(
        BuildContext context, String nombre, Uint8List bytes, String mime) =>
    _entregar(context, nombre, () async {
      nombre = nombreSeguro(nombre);
      final dir = await getTemporaryDirectory();
      final archivo = File('${dir.path}/$_carpetaEntregas/$nombre');
      await archivo.parent.create(recursive: true);
      try {
        await archivo.writeAsBytes(bytes, flush: true);
        // share_plus comparte su propia copia, así que esta se puede borrar al volver.
        final resultado = await SharePlus.instance.share(
            ShareParams(files: [XFile(archivo.path, mimeType: mime)], subject: nombre));
        return resultado.status != ShareResultStatus.dismissed;
      } finally {
        if (await archivo.exists()) await archivo.delete();
      }
    });

Future<bool> _entregar(
  BuildContext context,
  String nombre,
  Future<bool> Function() tarea,
) async {
  if (!_puedeExportar(context)) return false;
  try {
    // Antes de entregar: si no se puede anotar, no sale.
    if (almacen.listo && !almacen.puede(Permiso.registrar)) {
      await almacen.anotarExportacion(nombreSeguro(nombre));
    }
    return await bloqueo.alSistema(tarea);
  } catch (e) {
    if (context.mounted) aviso(context, tr('No se pudo entregar el archivo: {0}', [mensajeError(e)]));
    return false;
  }
}

Future<void> generarPdf(
    BuildContext context, String nombre, Future<Uint8List> Function() crear) async {
  try {
    final bytes = await crear();
    if (context.mounted) await entregarArchivo(context, nombre, bytes, mimePdf);
  } catch (e) {
    if (context.mounted) aviso(context, tr('No se pudo generar el informe: {0}', [mensajeError(e)]));
  }
}

/// Etiqueta encima del control y, si hace falta, una ayuda debajo.
class Etiquetado extends StatelessWidget {
  const Etiquetado(this.etiqueta, this.control, {super.key, this.nota});
  final String etiqueta;
  final Widget control;
  final String? nota;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // El control ya se anuncia con su etiqueta.
        ExcludeSemantics(
          child: Text(etiqueta, style: Theme.of(context).textTheme.bodySmall),
        ),
        const SizedBox(height: 5),
        Semantics(label: etiqueta, child: control),
        if (nota != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(nota!, style: Theme.of(context).textTheme.bodySmall),
          ),
      ],
    ),
  );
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
    return Etiquetado(
      etiqueta,
      DropdownButtonFormField<String>(
        icon: const Icono(Iconos.abajo, tamano: 20),
        style: Theme.of(context).textTheme.bodyLarge,
        key: ValueKey('$etiqueta:$valor'),
        initialValue: opciones.containsKey(valor) ? valor : null,
        isExpanded: true,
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

/// Campo de la iglesia: uno conocido, u otro que se escribe.
class SelectorCampo extends StatefulWidget {
  const SelectorCampo(this.control, {super.key, this.alCambiar});
  final TextEditingController control;
  final VoidCallback? alCambiar;
  @override
  State<SelectorCampo> createState() => _SelectorCampoState();
}

class _SelectorCampoState extends State<SelectorCampo> {
  static const _otro = '*';
  late String _valor = _de(widget.control.text);

  static String _de(String texto) => texto.trim().isEmpty
      ? ''
      : camposConocidos.any((c) => c.$2 == texto.trim())
      ? texto.trim()
      : _otro;

  void _elegir(String? v) {
    if (v == null || v == _valor) return;
    setState(() => _valor = v);
    widget.control.text = v == _otro ? '' : v;
    widget.alCambiar?.call();
  }

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Etiquetado(
          tr('Campo (asociación o misión)'),
          DropdownButtonFormField<String>(
            icon: const Icono(Iconos.abajo, tamano: 20),
            style: textos.bodyLarge,
            initialValue: _valor.isEmpty ? null : _valor,
            hint: Text(tr('Elija su campo')),
            isExpanded: true,
            itemHeight: null,
            selectedItemBuilder: (_) => [
              for (final (_, nombre) in camposConocidos) Text(nombre, overflow: TextOverflow.ellipsis),
              Text(tr('Otro')),
            ],
            items: [
              for (final (sigla, nombre) in camposConocidos)
                DropdownMenuItem(
                  value: nombre,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [Text(nombre), Text(sigla, style: textos.bodySmall)],
                    ),
                  ),
                ),
              DropdownMenuItem(value: _otro, child: Text(tr('Otro'))),
            ],
            onChanged: _elegir,
          ),
        ),
        if (_valor == _otro)
          Campo(tr('Nombre del campo'), widget.control, alCambiar: (_) => widget.alCambiar?.call()),
      ],
    );
  }
}

/// En iOS, pedir el signo cambia el teclado de números por uno de símbolos: solo donde hace falta.
TextInputType _tecladoNumerico({bool negativo = false}) =>
    TextInputType.numberWithOptions(decimal: true, signed: negativo || !esIOS);

/// El teclado de números del iPhone no trae tecla para cerrarlo: se cierra al tocar fuera.
/// Al arrastrar para desplazarse, sigue abierto.
class CierraTeclado extends StatefulWidget {
  const CierraTeclado({super.key, required this.child});
  final Widget child;
  @override
  State<CierraTeclado> createState() => _CierraTecladoState();
}

class _CierraTecladoState extends State<CierraTeclado> {
  Offset? _inicio;

  @override
  Widget build(BuildContext context) => !esIOS
      ? widget.child
      : Actions(
          actions: {
            EditableTextTapOutsideIntent: CallbackAction<EditableTextTapOutsideIntent>(
              onInvoke: (i) => _inicio = i.pointerDownEvent.position,
            ),
            EditableTextTapUpOutsideIntent: CallbackAction<EditableTextTapUpOutsideIntent>(
              onInvoke: (i) {
                final inicio = _inicio;
                _inicio = null;
                if (inicio != null && (i.pointerUpEvent.position - inicio).distance < kTouchSlop) {
                  i.focusNode.unfocus();
                }
                return null;
              },
            ),
          },
          child: widget.child,
        );
}

class Campo extends StatelessWidget {
  const Campo(this.etiqueta, this.control,
      {super.key, this.numero = false, this.negativo = false, this.teclado, this.alCambiar, this.nota, this.enfocar = false});
  final String etiqueta;
  final TextEditingController control;
  final bool numero;

  /// Admite un signo menos.
  final bool negativo;

  /// Otro teclado, como el de teléfono o el de solo dígitos.
  final TextInputType? teclado;
  final ValueChanged<String>? alCambiar;
  final String? nota;
  final bool enfocar;

  @override
  Widget build(BuildContext context) => Etiquetado(
    etiqueta,
    TextField(contextMenuBuilder: menuDeTexto, magnifierConfiguration: lupa(context), 
      controller: control,
      autofocus: enfocar,
      style: Theme.of(context).textTheme.bodyLarge,
      keyboardType: teclado ?? (numero ? _tecladoNumerico(negativo: negativo) : TextInputType.text),
      textCapitalization: TextCapitalization.sentences,
      onChanged: alCambiar,
    ),
    nota: nota,
  );
}

/// Monto dentro de una fila, sin etiqueta propia: la dice la fila.
class CampoMonto extends StatelessWidget {
  const CampoMonto(this.etiqueta, this.control,
      {super.key, this.alCambiar, this.ancho = 124, this.entero = false});
  final String etiqueta;
  final TextEditingController control;
  final VoidCallback? alCambiar;
  final double ancho;
  final bool entero;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: ancho,
    child: Semantics(
      label: etiqueta,
      child: TextField(contextMenuBuilder: menuDeTexto, magnifierConfiguration: lupa(context), 
        controller: control,
        textAlign: entero ? TextAlign.center : TextAlign.end,
        keyboardType: entero ? TextInputType.number : _tecladoNumerico(),
        textInputAction: TextInputAction.next,
        style: TextStyle(
          fontFamily: Marca.de(context).cifras,
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: Theme.of(context).colorScheme.onSurface,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
        onChanged: (_) => alCambiar?.call(),
        decoration: InputDecoration(
          hintText: entero ? '0' : '0.00',
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        ),
      ),
    ),
  );
}

/// Fecha en la barra superior de un formulario.
class BotonFecha extends StatelessWidget {
  const BotonFecha(this.fecha, this.alCambiar, {super.key});
  final DateTime fecha;
  final ValueChanged<DateTime> alCambiar;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: !almacen.puede(Permiso.registrar) ? null : () async {
      final elegida = await elegirFecha(context, fecha);
      if (elegida != null) alCambiar(elegida);
    },
    child: Semantics(
      label: tr('Cambiar la fecha'),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(fechaBreve(fecha)),
          const SizedBox(width: 4),
          const Icono(Iconos.abajo, tamano: 18),
        ],
      ),
    ),
  );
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
    return Etiquetado(
      etiqueta,
      InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () async {
          final elegido = await elegirFecha(context, v, permiteSiguiente: opcional);
          if (elegido != null) alCambiar(elegido);
        },
        child: InputDecorator(
          decoration: InputDecoration(
            suffixIcon: opcional && v != null
                ? IconButton(
                    tooltip: tr('Quitar fecha'),
                    icon: const Icono(Iconos.quitar, tamano: 20),
                    onPressed: () => alCambiar(null),
                  )
                : const Icono(Iconos.fecha, tamano: 20),
          ),
          child: Text(
            v == null ? tr('Sin fecha') : fechaBreve(v),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodyLarge,
          ),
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

Map<String, String> opcionesCuentas(Libro l) => {for (final c in l.cuentas) c.id: c.rotulo};
Map<String, String> opcionesDeptos(Libro l) => {for (final c in l.departamentos) c.id: c.rotulo};
Map<String, String> opcionesConceptos(Libro l) => {for (final c in l.conceptos) c.id: c.rotulo};
Map<String, String> opcionesCategorias(Libro l) => {for (final c in l.categorias) c.id: c.rotulo};
Map<String, String> get opcionesMetodos => {for (final m in metodosPago) m: trDato(m)};
