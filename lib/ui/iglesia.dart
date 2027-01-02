// Perfil de la iglesia: sus datos, responsables, configuración y borrado.
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../almacen.dart';
import '../aportantes.dart';
import '../contabilidad.dart';
import '../formato.dart';
import '../gestion.dart';
import '../idioma.dart';
import '../logo.dart';
import '../modelos.dart';
import '../permisos.dart';
import 'adaptable.dart';
import 'ajustes.dart';
import 'aportantes.dart';
import 'comunes.dart';
import 'configuracion.dart';
import 'gestion_local.dart';
import 'iconos.dart';
import 'navegacion.dart';
import 'perfiles.dart';
import 'recorte_logo.dart';
import 'respaldo.dart';
import 'vista_informe.dart';

/// «fue el 20 de marzo», con el año si no es el actual.
String _cuando(DateTime f) =>
    f.year == DateTime.now().year ? diaDelMes(f) : conAnio(diaDelMes(f), f.year);

class PantallaIglesia extends StatelessWidget {
  const PantallaIglesia({super.key});

  Future<void> _salir(BuildContext context) async {
    if (almacen.conPerfiles) {
      almacen.salir();
      return;
    }
    final si = await confirmar(
      context,
      tr('Cerrar sesión'),
      tr(
        'Todavía no hay perfiles: cualquiera que abra la app puede entrar. '
        'Cree primero un perfil con PIN para poder cerrar la sesión.',
      ),
      boton: tr('Crear perfil'),
    );
    if (si && context.mounted) abrir(context, const PantallaPerfiles());
  }

  @override
  Widget build(BuildContext context) {
    final d = almacen.datos;
    final t = Theme.of(context).textTheme;
    final error = Theme.of(context).colorScheme.error;
    final perfiles = d.tipo('Perfil').length;
    final respaldo = d.ultimoRespaldo;
    final responsables = [
      (d.tesorero, tr('Tesorero(a), firma siempre')),
      (d.anciano, tr('Primer anciano, firma siempre')),
      (d.mayordomia, tr('Dir. de Mayordomía, firma si se pide')),
      (d.diacono, tr('Diácono, firma si se pide')),
      (d.auditorLocal, tr('Auditor local, entra a consultar')),
      (d.auditorExterno, tr('Auditor externo, analiza los informes')),
    ].where((r) => r.$1.trim().isNotEmpty);
    final faltan = d.tesorero.trim().isEmpty || d.anciano.trim().isEmpty;
    final administra = almacen.puede(Permiso.administrar);
    final editar = almacen.puede(Permiso.reglas)
        ? () => abrir(context, const FormIglesia())
        : null;

    Widget dato(String nombre, String valor) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(nombre, style: t.bodySmall?.copyWith(color: suaveEnAzul)),
        Text(
          valor.trim().isEmpty ? tr('Sin anotar') : valor,
          style: t.titleSmall?.copyWith(color: Colors.white, fontSize: 15),
        ),
      ],
    );

    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        ColoredBox(
          color: Marca.de(context).azul,
          child: SafeArea(
            bottom: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding:
                      const EdgeInsets.fromLTRB(20, 20, 16, 18) +
                      EdgeInsets.symmetric(horizontal: orilla(context, pagina: true)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const LogoIglesia(),
                          Expanded(
                            child: Text(
                              d.iglesia.trim().isEmpty ? tr('Su iglesia') : d.iglesia,
                              style: t.headlineMedium?.copyWith(
                                color: Colors.white,
                                fontFamily: Marca.de(context).cifras,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          if (editar != null) OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              side: const BorderSide(color: Color(0xFF54687F)),
                              minimumSize: const Size(64, 44),
                              shape: const StadiumBorder(),
                            ),
                            onPressed: editar,
                            child: Text(tr('Editar')),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 24,
                        runSpacing: 8,
                        children: [
                          dato(tr('Distrito'), d.distrito),
                          dato(tr('Zona'), d.zona),
                          dato(tr('Campo'), d.asociacion),
                        ],
                      ),
                    ],
                  ),
                ),
                const BarraDosColores(0.55, alto: 10),
              ],
            ),
          ),
        ),
        Padding(
          padding: margen(context, arriba: 0, abajo: 0, pagina: true),
          child: Columnas(
            [
              Titulo(tr('Responsables')),
              Grupo([
                for (final (nombre, cargo) in responsables)
                  Renglon(nombre, inicial: Iniciales(nombre), nota: cargo, alTocar: editar),
                if (faltan && editar != null)
                  Renglon(
                    tr('Agregar tesorero y primer anciano'),
                    icono: Iconos.agregar,
                    nota: tr('Sus firmas van en todos los informes'),
                    alTocar: editar,
                  ),
                if (administra) Renglon(
                  tr('Perfiles y PIN'),
                  icono: Iconos.perfiles,
                  nota: switch (perfiles) {
                    0 => tr('Sin perfiles: cualquiera que abra la app puede entrar'),
                    1 => tr('1 persona puede entrar'),
                    _ => tr('{0} personas pueden entrar', [perfiles]),
                  },
                  alTocar: () => abrir(context, const PantallaPerfiles()),
                ),
              ]),
              const SizedBox(height: 8),
              Grupo([
                Renglon(
                  tr('Directorio de aportantes'),
                  icono: Iconos.directorio,
                  nota: tr('Nombres y códigos de los sobres'),
                  alTocar: () => abrir(context, const PantallaAportantes()),
                ),
              ]),
            ],
            [
              Titulo(tr('Configuración')),
              Grupo([
                Renglon(
                  tr('Reglas del libro'),
                  icono: Iconos.porcentajes,
                  nota: tr('Cuentas, departamentos, conceptos e impuesto'),
                  alTocar: () => abrir(context, const PantallaReglas()),
                ),
                Renglon(
                  tr('Aplicación'),
                  icono: Iconos.ajustes,
                  nota: tr('Idioma, tema, tamaño, letra, seguridad y avisos'),
                  alTocar: () => abrir(context, const PantallaConfiguracion()),
                ),
              ]),
              Titulo(tr('Datos')),
              Grupo([
                if (administra) Renglon(
                  tr('Crear un respaldo'),
                  icono: Iconos.respaldo,
                  nota: respaldo == null
                      ? tr('Todavía no ha hecho ninguno')
                      : tr('El último fue el {0}', [_cuando(respaldo)]),
                  alTocar: () => crearRespaldo(context),
                ),
                if (administra) Renglon(
                  tr('Restaurar desde un respaldo'),
                  icono: Iconos.restaurar,
                  alTocar: () => abrir(context, const PantallaRespaldo()),
                ),
                Renglon(
                  tr('Bitácora de cambios'),
                  icono: Iconos.historial,
                  nota: tr('Quién cambió qué, y por qué'),
                  alTocar: () => abrir(context, const GestionLocal(Seccion.historial)),
                ),
              ]),
              const SizedBox(height: 8),
              Grupo([
                if (almacen.conPerfiles)
                  Renglon(
                    tr('Cambiar mi PIN'),
                    icono: Iconos.llave,
                    nota: '${almacen.usuario}, ${describirRol(almacen.rol).nombre}',
                    alTocar: () => cambiarMiPin(context),
                  ),
                Renglon(
                  tr('Cerrar sesión'),
                  icono: Iconos.salir,
                  nota: tr('Los datos se quedan en este dispositivo'),
                  alTocar: () => _salir(context),
                ),
                if (administra) Renglon(
                  tr('Eliminar todos los datos'),
                  icono: Iconos.eliminar,
                  color: error,
                  colorTitulo: error,
                  alTocar: () => abrir(context, const PantallaEliminar()),
                ),
              ]),
            ],
          ),
        ),
      ],
    );
  }
}

class FormIglesia extends StatefulWidget {
  const FormIglesia({super.key});
  @override
  State<FormIglesia> createState() => _FormIglesiaState();
}

class _FormIglesiaState extends State<FormIglesia> with GuardarUnaVez, AvisaAlSalir {
  static TextEditingController _c(String v) => TextEditingController(text: v);

  final iglesia = _c(almacen.datos.iglesia);
  final distrito = _c(almacen.datos.distrito);
  final zona = _c(almacen.datos.zona);
  final asociacion = _c(almacen.datos.asociacion);
  final direccion = _c(almacen.datos.direccion);
  final telefono = _c(almacen.datos.telefono);
  final tesorero = _c(almacen.datos.tesorero);
  final anciano = _c(almacen.datos.anciano);
  final mayordomia = _c(almacen.datos.mayordomia);
  final diacono = _c(almacen.datos.diacono);
  final auditorLocal = _c(almacen.datos.auditorLocal);
  final auditorExterno = _c(almacen.datos.auditorExterno);
  late final _todos = [
    iglesia, distrito, zona, asociacion, direccion, telefono, //
    tesorero, anciano, mayordomia, diacono, auditorLocal, auditorExterno,
  ];
  String logo = almacen.datos.logo;
  Uint8List? _vista = almacen.logo;
  String _avisoLogo = '';

  @override
  List<Object?> get valores => [for (final c in _todos) c.text, logo];

  @override
  void dispose() {
    for (final c in _todos) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _elegirLogo() async {
    try {
      final f = await elegirArchivo(maximo: 15000000, imagenes: context);
      if (f == null) return;
      final imagen = await abrirLogo(f.bytes);
      if (!mounted) {
        imagen.dispose();
        return;
      }
      final png = await Navigator.push<Uint8List>(
        context,
        MaterialPageRoute(builder: (_) => PantallaRecorte(imagen)),
      );
      if (png == null || !mounted) return;
      setState(() {
        logo = base64Encode(png);
        _vista = png;
        _avisoLogo = '';
      });
    } catch (e) {
      if (mounted) setState(() => _avisoLogo = mensajeError(e));
    }
  }

  Future<void> _guardar() async {
    if (iglesia.text.trim().isEmpty) {
      aviso(context, tr('Escriba el nombre de la iglesia'));
      return;
    }
    final z = leerZona(zona.text);
    if (zona.text.trim().isNotEmpty && z.isEmpty) {
      aviso(context, tr('La zona es un número del 1 al 99'));
      return;
    }
    // La emisora es de un solo campo: al cambiarlo se propone su porcentaje, sin imponerlo.
    final sugerida = radioSugerida(asociacion.text);
    final ofrenda = almacen.libro.conceptos.where((c) => c.id == 'ofrenda').firstOrNull;
    var cambiarRadio = false;
    if (ofrenda != null &&
        asociacion.text.trim() != almacen.datos.asociacion.trim() &&
        radioSugerida(almacen.datos.asociacion) != sugerida &&
        ofrenda.radio != sugerida &&
        ofrenda.local + ofrenda.radio >= sugerida) {
      cambiarRadio = await confirmar(
        context,
        tr('Radio Amanecer'),
        tr('En este campo se suele apartar {0} de la ofrenda para la radio, y ahora aparta {1}. '
            '¿Cambiarlo? Solo afecta a los ingresos nuevos.', [pct(sugerida), pct(ofrenda.radio)]),
        boton: tr('Cambiar a {0}', [pct(sugerida)]),
        cancelar: tr('Dejarlo igual'),
      );
      if (!mounted) return;
    }
    await guardarYCerrar(() {
      final d = almacen.datos;
      if (cambiarRadio) {
        Calculo(d.libro).fijarReglas();
        d.libro.conceptos.firstWhere((c) => c.id == 'ofrenda').radio = sugerida;
      }
      d
        ..iglesia = iglesia.text.trim()
        ..distrito = distrito.text.trim()
        ..zona = z
        ..asociacion = asociacion.text.trim()
        ..direccion = direccion.text.trim()
        ..telefono = telefono.text.trim()
        ..tesorero = tesorero.text.trim()
        ..anciano = anciano.text.trim()
        ..mayordomia = mayordomia.text.trim()
        ..diacono = diacono.text.trim()
        ..auditorLocal = auditorLocal.text.trim()
        ..auditorExterno = auditorExterno.text.trim()
        ..logo = logo
        ..anotarFirmantes(almacen.usuario);
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    void ver(String _) => setState(() {});
    // El mismo texto que arma el informe.
    final muestra = Datos.inicial()
      ..distrito = distrito.text
      ..zona = leerZona(zona.text)
      ..asociacion = asociacion.text
      ..direccion = direccion.text
      ..telefono = telefono.text;
    return protegido(
      Scaffold(
        appBar: AppBar(title: Text(tr('Datos de la iglesia'))),
        body: CuerpoFormulario(
          permiso: Permiso.reglas,
          campos: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
              child: Text(tr('Así saldrá en los informes y recibos')),
            ),
            Papel(
              child: Membrete(
                iglesia: iglesia.text,
                ubicacion: muestra.ubicacion,
                contacto: muestra.contacto,
                logo: _vista,
              ),
            ),
            Titulo(tr('Logo de la iglesia')),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(tr('Use una imagen de 400 × 400 píxeles o más. Después podrá moverla y acercarla.')),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: _elegirLogo,
                      icon: const Icono(Iconos.subir, tamano: 20),
                      label: Text(_vista == null ? tr('Elegir imagen') : tr('Cambiar imagen')),
                    ),
                    if (_vista != null)
                      TextButton(
                        onPressed: () => setState(() {
                          logo = '';
                          _vista = null;
                          _avisoLogo = '';
                        }),
                        child: Text(tr('Quitar imagen')),
                      ),
                    if (_avisoLogo.isNotEmpty || _vista == null) ...[
                      const SizedBox(height: 8),
                      Text(
                        _avisoLogo.isNotEmpty
                            ? _avisoLogo
                            : tr('Todavía no hay imagen. Los informes saldrán sin logo.'),
                        style: t.bodySmall,
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Titulo(tr('Iglesia')),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(tr('Nombre oficial'), style: t.bodySmall),
                  Text(tr(nombreOficial), style: t.bodyLarge),
                ],
              ),
            ),
            Campo(tr('Nombre de la iglesia local'), iglesia, alCambiar: ver),
            Pareja(
              Campo(tr('Distrito'), distrito, alCambiar: ver),
              Campo(tr('Zona'), zona, teclado: TextInputType.number, alCambiar: ver),
              flexUno: 2,
            ),
            SelectorCampo(asociacion, alCambiar: () => ver('')),
            Campo(tr('Dirección'), direccion, alCambiar: ver),
            Campo(tr('Teléfono'), telefono, teclado: TextInputType.phone, alCambiar: ver),
            Titulo(tr('Firman siempre')),
            Campo(tr('Tesorero o tesorera'), tesorero),
            Campo(tr('Primer anciano'), anciano),
            Titulo(tr('Firman si se pide')),
            Campo(tr('Director o directora de Mayordomía'), mayordomia),
            Campo(tr('Diácono'), diacono),
            Titulo(tr('Auditoría')),
            Campo(tr('Auditor local'), auditorLocal),
            Campo(tr('Auditor externo'), auditorExterno),
          ],
          pie: SizedBox(
            width: double.infinity,
            child: FilledButton(onPressed: _guardar, child: Text(tr('Guardar cambios'))),
          ),
        ),
      ),
    );
  }
}

class PantallaEliminar extends StatefulWidget {
  const PantallaEliminar({super.key});
  @override
  State<PantallaEliminar> createState() => _PantallaEliminarState();
}

class _PantallaEliminarState extends State<PantallaEliminar> {
  final _texto = TextEditingController();
  bool _ocupado = false;

  @override
  void dispose() {
    _texto.dispose();
    super.dispose();
  }

  Future<void> _eliminar() async {
    if (_ocupado) return;
    setState(() => _ocupado = true);
    final mensajes = ScaffoldMessenger.of(context);
    final rutas = Navigator.of(context);
    try {
      await almacen.eliminarTodo();
      await limpiarTemporales();
      navegacion.ir(Navegacion.inicio, VistaLibro.movimientos);
      if (rutas.mounted) rutas.popUntil((r) => r.isFirst);
      mensajes.showSnackBar(SnackBar(content: Text(tr('Se eliminaron todos los datos'))));
    } catch (e) {
      if (mounted) {
        aviso(context, tr('No se eliminó todo: {0}', [mensajeError(e)]));
        setState(() => _ocupado = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: almacen,
    builder: (context, _) {
      final d = almacen.datos;
      final t = Theme.of(context).textTheme;
      final colores = Theme.of(context).colorScheme;
      final clave = d.iglesia.trim().isEmpty ? tr('ELIMINAR') : d.iglesia.trim();
      final coincide = normal(_texto.text) == normal(clave);
      final respaldo = d.ultimoRespaldo;
      return Scaffold(
        appBar: AppBar(title: Text(tr('Eliminar todos los datos'))),
        body: CuerpoFormulario(
          permiso: Permiso.administrar,
          campos: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
              child: Text(
                tr('La app quedará vacía en este dispositivo. No se puede deshacer.'),
                style: t.bodyLarge,
              ),
            ),
            Titulo(tr('Se borrará')),
            Grupo([
              for (final x in [
                tr('El libro de todos los años'),
                tr('Los datos de la iglesia y el directorio de aportantes'),
                tr('Los perfiles, la agenda y la bitácora'),
                tr('Las copias automáticas del dispositivo'),
              ])
                Renglon(x, icono: Iconos.quitar, color: colores.error),
            ]),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 4, 12),
              child: Text(
                tr(
                  'Los respaldos que guardó fuera de la app no se borran. '
                  '{0}',
                  [
                    respaldo == null
                        ? tr('Todavía no ha hecho ninguno.')
                        : tr('El último es del {0}.', [_cuando(respaldo)]),
                  ],
                ),
              ),
            ),
            OutlinedButton.icon(
              onPressed: _ocupado ? null : () => crearRespaldo(context),
              icon: const Icono(Iconos.respaldo, tamano: 20),
              label: Text(tr('Crear un respaldo antes')),
            ),
            const SizedBox(height: 20),
            Campo(
              tr('Escriba «{0}» para confirmar', [clave]),
              _texto,
              alCambiar: (_) => setState(() {}),
            ),
          ],
          pie: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: colores.error,
                  foregroundColor: colores.onError,
                ),
                onPressed: coincide && !_ocupado ? _eliminar : null,
                child: Text(_ocupado ? tr('Eliminando…') : tr('Eliminar todos los datos')),
              ),
              TextButton(
                onPressed: _ocupado ? null : () => Navigator.pop(context),
                child: Text(tr('Cancelar')),
              ),
            ],
          ),
        ),
      );
    },
  );
}
