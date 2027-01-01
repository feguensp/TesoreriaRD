// Perfil de la iglesia: sus datos, responsables, configuración y borrado.
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../almacen.dart';
import '../formato.dart';
import '../gestion.dart';
import '../logo.dart';
import '../modelos.dart';
import 'ajustes.dart';
import 'aportantes.dart';
import 'comunes.dart';
import 'configuracion.dart';
import 'gestion_local.dart';
import 'iconos.dart';
import 'navegacion.dart';
import 'respaldo.dart';
import 'vista_informe.dart';

/// «fue el 20 de marzo», con el año si no es el actual.
String _cuando(DateTime f) =>
    '${diaDelMes(f)}${f.year == DateTime.now().year ? '' : ' de ${f.year}'}';

class PantallaIglesia extends StatelessWidget {
  const PantallaIglesia({super.key});

  Future<void> _salir(BuildContext context) async {
    if (almacen.conPerfiles) {
      almacen.salir();
      return;
    }
    final si = await confirmar(
      context,
      'Cerrar sesión',
      'Todavía no hay perfiles: cualquiera que abra la app puede entrar. '
          'Cree primero un perfil con clave para poder cerrar la sesión.',
      boton: 'Crear perfil',
    );
    if (si && context.mounted) abrir(context, const GestionLocal(Seccion.perfiles));
  }

  @override
  Widget build(BuildContext context) {
    final d = almacen.datos;
    final t = Theme.of(context).textTheme;
    final error = Theme.of(context).colorScheme.error;
    final perfiles = d.tipo('Perfil').length;
    final respaldo = d.ultimoRespaldo;
    final responsables = [
      (d.tesorero, 'Tesorero(a), firma siempre'),
      (d.anciano, 'Anciano, firma siempre'),
      (d.mayordomia, 'Dir. de Mayordomía, firma si se pide'),
      (d.diacono, 'Diácono, firma si se pide'),
      (d.auditorLocal, 'Auditor local, entra a consultar'),
      (d.auditorExterno, 'Auditor externo, analiza los informes'),
    ].where((r) => r.$1.trim().isNotEmpty);
    final faltan = d.tesorero.trim().isEmpty || d.anciano.trim().isEmpty;
    void editar() => abrir(context, const FormIglesia());

    Widget dato(String nombre, String valor) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(nombre, style: t.bodySmall?.copyWith(color: suaveEnAzul)),
        Text(
          valor.trim().isEmpty ? 'Sin anotar' : valor,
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
                  padding: const EdgeInsets.fromLTRB(20, 20, 16, 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const LogoIglesia(),
                          Expanded(
                            child: Text(
                              d.iglesia.trim().isEmpty ? 'Su iglesia' : d.iglesia,
                              style: t.headlineMedium?.copyWith(
                                color: Colors.white,
                                fontFamily: Marca.de(context).cifras,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              side: const BorderSide(color: Color(0xFF54687F)),
                              minimumSize: const Size(64, 44),
                              shape: const StadiumBorder(),
                            ),
                            onPressed: editar,
                            child: const Text('Editar'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 24,
                        runSpacing: 8,
                        children: [
                          dato('Distrito', d.distrito),
                          dato('Zona', d.zona),
                          dato('Campo', d.asociacion),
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
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Titulo('Responsables'),
              Grupo([
                for (final (nombre, cargo) in responsables)
                  Renglon(
                    nombre,
                    inicial: Iniciales(nombre),
                    nota: cargo,
                    alTocar: editar,
                  ),
                if (faltan)
                  Renglon(
                    'Agregar tesorero y anciano',
                    icono: Iconos.agregar,
                    nota: 'Sus firmas van en todos los informes',
                    alTocar: editar,
                  ),
                Renglon(
                  'Perfiles y claves de acceso',
                  icono: Iconos.perfiles,
                  nota: switch (perfiles) {
                    0 => 'Sin claves: cualquiera que abra la app puede entrar',
                    1 => '1 persona puede entrar',
                    _ => '$perfiles personas pueden entrar',
                  },
                  alTocar: () => abrir(context, const GestionLocal(Seccion.perfiles)),
                ),
              ]),
              const SizedBox(height: 8),
              Grupo([
                Renglon(
                  'Directorio de aportantes',
                  icono: Iconos.directorio,
                  nota: 'Nombres y códigos de los sobres',
                  alTocar: () => abrir(context, const PantallaAportantes()),
                ),
              ]),
              const Titulo('Configuración'),
              Grupo([
                Renglon(
                  'Reglas del libro',
                  icono: Iconos.porcentajes,
                  nota: 'Cuentas, departamentos, conceptos e impuesto',
                  alTocar: () => abrir(context, const PantallaReglas()),
                ),
                Renglon(
                  'Aplicación',
                  icono: Iconos.ajustes,
                  nota: 'Apariencia, letra, huella y avisos',
                  alTocar: () => abrir(context, const PantallaConfiguracion()),
                ),
              ]),
              const Titulo('Datos'),
              Grupo([
                Renglon(
                  'Crear un respaldo',
                  icono: Iconos.respaldo,
                  nota: respaldo == null
                      ? 'Todavía no ha hecho ninguno'
                      : 'El último fue el ${_cuando(respaldo)}',
                  alTocar: () => crearRespaldo(context),
                ),
                Renglon(
                  'Restaurar desde un respaldo',
                  icono: Iconos.restaurar,
                  alTocar: () => abrir(context, const PantallaRespaldo()),
                ),
                Renglon(
                  'Bitácora de cambios',
                  icono: Iconos.historial,
                  nota: 'Quién cambió qué, y por qué',
                  alTocar: () => abrir(context, const GestionLocal(Seccion.historial)),
                ),
              ]),
              const SizedBox(height: 8),
              Grupo([
                Renglon(
                  'Cerrar sesión',
                  icono: Iconos.salir,
                  nota: 'Los datos se quedan en este teléfono',
                  alTocar: () => _salir(context),
                ),
                Renglon(
                  'Eliminar todos los datos',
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
      final f = await elegirArchivo(maximo: 15000000);
      if (f == null) return;
      final r = await prepararLogo(f.bytes);
      if (!mounted) return;
      setState(() {
        logo = base64Encode(r.bytes);
        _vista = r.bytes;
        _avisoLogo = r.recortada ? 'La imagen no era cuadrada. Se usó la parte del centro.' : '';
      });
    } catch (e) {
      if (mounted) setState(() => _avisoLogo = mensajeError(e));
    }
  }

  Future<void> _guardar() async {
    if (iglesia.text.trim().isEmpty) {
      aviso(context, 'Escriba el nombre de la iglesia');
      return;
    }
    final z = leerZona(zona.text);
    if (zona.text.trim().isNotEmpty && z.isEmpty) {
      aviso(context, 'La zona es un número del 1 al 99');
      return;
    }
    await guardarYCerrar(() {
      final d = almacen.datos;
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
        ..logo = logo;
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
        appBar: AppBar(title: const Text('Datos de la iglesia')),
        body: CuerpoFormulario(
          campos: [
            const Padding(
              padding: EdgeInsets.fromLTRB(4, 0, 4, 8),
              child: Text('Así saldrá en los informes y recibos'),
            ),
            Papel(
              child: Membrete(
                iglesia: iglesia.text,
                ubicacion: muestra.ubicacion,
                contacto: muestra.contacto,
                logo: _vista,
              ),
            ),
            const Titulo('Logo de la iglesia'),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text('Use una imagen cuadrada de 400 × 400 píxeles o más.'),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: _elegirLogo,
                      icon: const Icono(Iconos.subir, tamano: 20),
                      label: Text(_vista == null ? 'Elegir imagen' : 'Cambiar imagen'),
                    ),
                    if (_vista != null)
                      TextButton(
                        onPressed: () => setState(() {
                          logo = '';
                          _vista = null;
                          _avisoLogo = '';
                        }),
                        child: const Text('Quitar imagen'),
                      ),
                    if (_avisoLogo.isNotEmpty || _vista == null) ...[
                      const SizedBox(height: 8),
                      Text(
                        _avisoLogo.isNotEmpty
                            ? _avisoLogo
                            : 'Todavía no hay imagen. Los informes saldrán sin logo.',
                        style: t.bodySmall,
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const Titulo('Iglesia'),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Nombre oficial', style: t.bodySmall),
                  Text(nombreOficial, style: t.bodyLarge),
                ],
              ),
            ),
            Campo('Nombre de la iglesia local', iglesia, alCambiar: ver),
            Pareja(
              Campo('Distrito', distrito, alCambiar: ver),
              Campo('Zona', zona, numero: true, nota: 'De 1 a 99', alCambiar: ver),
              flexUno: 2,
            ),
            Campo('Campo (asociación o misión)', asociacion, alCambiar: ver),
            Campo('Dirección', direccion, alCambiar: ver),
            Campo('Teléfono', telefono, alCambiar: ver),
            const Titulo('Firman siempre'),
            Campo('Tesorero o tesorera', tesorero),
            Campo('Anciano', anciano),
            const Titulo('Firman si se pide'),
            Campo('Director o directora de Mayordomía', mayordomia),
            Campo('Diácono', diacono),
            const Titulo('Auditoría'),
            Campo(
              'Auditor local',
              auditorLocal,
              nota: 'Para que entre a consultar, créele un perfil de Revisión',
            ),
            Campo(
              'Auditor externo',
              auditorExterno,
              nota: 'Analiza los informes. No entra a la app',
            ),
          ],
          pie: SizedBox(
            width: double.infinity,
            child: FilledButton(onPressed: _guardar, child: const Text('Guardar cambios')),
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
      mensajes.showSnackBar(const SnackBar(content: Text('Se eliminaron todos los datos')));
    } catch (e) {
      if (mounted) {
        aviso(context, 'No se eliminó todo: ${mensajeError(e)}');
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
      final clave = d.iglesia.trim().isEmpty ? 'ELIMINAR' : d.iglesia.trim();
      final coincide = normal(_texto.text) == normal(clave);
      final respaldo = d.ultimoRespaldo;
      return Scaffold(
        appBar: AppBar(title: const Text('Eliminar todos los datos')),
        body: CuerpoFormulario(
          campos: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
              child: Text(
                'La app quedará vacía en este teléfono. No se puede deshacer.',
                style: t.bodyLarge,
              ),
            ),
            const Titulo('Se borrará'),
            Grupo([
              for (final x in const [
                'El libro de todos los años',
                'Los datos de la iglesia y el directorio de aportantes',
                'Los perfiles, la agenda y la bitácora',
                'Las copias automáticas del teléfono',
              ])
                Renglon(x, icono: Iconos.quitar, color: colores.error),
            ]),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 4, 12),
              child: Text(
                'Los respaldos que guardó fuera de la app no se borran. '
                '${respaldo == null ? 'Todavía no ha hecho ninguno.' : 'El último es del ${_cuando(respaldo)}.'}',
              ),
            ),
            OutlinedButton.icon(
              onPressed: _ocupado ? null : () => crearRespaldo(context),
              icon: const Icono(Iconos.respaldo, tamano: 20),
              label: const Text('Crear un respaldo antes'),
            ),
            const SizedBox(height: 20),
            Campo('Escriba «$clave» para confirmar', _texto, alCambiar: (_) => setState(() {})),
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
                child: Text(_ocupado ? 'Eliminando…' : 'Eliminar todos los datos'),
              ),
              TextButton(
                onPressed: _ocupado ? null : () => Navigator.pop(context),
                child: const Text('Cancelar'),
              ),
            ],
          ),
        ),
      );
    },
  );
}
