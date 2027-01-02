// Guía del primer arranque. Lo escrito se guarda al terminar o al saltar.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../almacen.dart';
import '../aportantes.dart';
import '../animaciones.dart';
import '../avisos.dart';
import '../datos_app.dart';
import '../formato.dart';
import '../gestion.dart';
import '../idioma.dart';
import '../modelos.dart';
import '../tema.dart';
import 'adaptable.dart';
import 'comunes.dart';
import 'iconos.dart';
import 'respaldo.dart';

enum _Paso { portada, iglesia, firmas, reparto, departamentos, saldos }

/// Una cuenta o un departamento mientras se prepara el libro.
class _Linea {
  _Linea(this.id, this.nombre, this.valor, [this.tipo = '']);
  final String id;
  String nombre;
  final TextEditingController valor;
  String tipo; // Solo en las cuentas: uno de [tiposCuenta]
  String get rotulo => rotuloDe(id, nombre);
}

class PantallaBienvenida extends StatefulWidget {
  const PantallaBienvenida({super.key});
  @override
  State<PantallaBienvenida> createState() => _PantallaBienvenidaState();
}

class _PantallaBienvenidaState extends State<PantallaBienvenida> {
  _Paso _paso = _Paso.portada;
  bool _ocupado = false;

  final Libro _l = almacen.libro;
  final _todos = <TextEditingController>[];
  late final iglesia = _c(almacen.datos.iglesia);
  late final distrito = _c(almacen.datos.distrito);
  late final zona = _c(almacen.datos.zona);
  late final asociacion = _c(almacen.datos.asociacion);
  late final tesorero = _c(almacen.datos.tesorero);
  late final anciano = _c(almacen.datos.anciano);

  late final Concepto _ofrenda = _l.conceptos.firstWhere((c) => c.id == 'ofrenda');
  late final campo = _c(_numero(_ofrenda.campo));
  late final mundial = _c(_numero(_ofrenda.mundial));
  late final radio = _c(_numero(_ofrenda.radio));
  late final List<_Linea> destinos = [
    for (final e in _ofrenda.otros.entries) _Linea(nuevoId(), e.key, _c(_numero(e.value))),
  ];
  bool _radioEscrita = false; // la escribió la persona: cambiar de campo no la toca
  late final impuesto = _c(_numero(_l.tasaImpuesto));

  late final List<_Linea> departamentos = [
    for (final d in _l.departamentos)
      if (d.id != idGastosGenerales) _Linea(d.id, d.nombre, _c(_numero(d.porcentaje))),
  ];
  late final List<_Linea> cuentas = [
    for (final c in _l.cuentas) _Linea(c.id, c.nombre, _c(''), c.tipo),
  ];
  late final pendiente = _c('');

  TextEditingController _c(String texto) {
    final c = TextEditingController(text: texto);
    _todos.add(c);
    return c;
  }

  /// Un porcentaje para editar, sin el signo.
  static String _numero(double v) => pct(v).replaceAll(RegExp(r'[^0-9.]'), '');

  @override
  void dispose() {
    for (final c in _todos) {
      c.dispose();
    }
    super.dispose();
  }

  void _ver() => setState(() {});

  List<TextEditingController> get _partes => [
    campo, mundial, radio,
    for (final x in destinos) x.valor,
  ];
  double get _local =>
      1 - _partes.fold(0.0, (a, c) => a + (leerPorcentaje(c.text) ?? 0));
  double get _generales =>
      1 - departamentos.fold(0.0, (a, x) => a + (leerPorcentaje(x.valor.text) ?? 0));
  int get _dinero => cuentas.fold(0, (a, x) => a + (leerMonto(x.valor.text) ?? 0));
  int get _propio => _dinero - (leerMonto(pendiente.text) ?? 0);

  /// Lo que falta corregir en el paso, o null si se puede seguir.
  String? _error(_Paso paso) {
    bool mal(Iterable<TextEditingController> campos) => campos.any((c) {
      final v = leerPorcentaje(c.text);
      return v == null || v < 0 || v > 1;
    });
    switch (paso) {
      case _Paso.portada || _Paso.firmas:
        return null;
      case _Paso.iglesia:
        if (iglesia.text.trim().isEmpty) return tr('Escriba el nombre de la iglesia');
        if (zona.text.trim().isNotEmpty && leerZona(zona.text).isEmpty) {
          return tr('La zona es un número del 1 al 99');
        }
        return null;
      case _Paso.reparto:
        if (mal(_partes)) return tr('Revise los porcentajes');
        if (_local < -0.000001) return tr('La suma de los porcentajes no puede pasar de 100%');
        final t = leerPorcentaje(impuesto.text);
        return t == null || t < 0 || t > 0.1 ? tr('Revise el porcentaje del impuesto') : null;
      case _Paso.departamentos:
        if (mal(departamentos.map((x) => x.valor))) return tr('Revise los porcentajes');
        return _generales < -0.000001
            ? tr('La suma de los porcentajes no puede pasar de 100%')
            : null;
      case _Paso.saldos:
        if (![...cuentas.map((x) => x.valor), pendiente].every((c) => montoValido(c.text))) return avisoMonto;
        return _propio < 0
            ? tr('Lo que falta por remitir no puede ser mayor que el dinero que hay')
            : null;
    }
  }

  /// Aplica los pasos anteriores a [hasta].
  void _aplicar(Datos d, int hasta) {
    final l = d.libro;
    if (hasta > _Paso.iglesia.index) {
      d
        ..iglesia = iglesia.text.trim()
        ..distrito = distrito.text.trim()
        ..zona = leerZona(zona.text)
        ..asociacion = asociacion.text.trim();
    }
    if (hasta > _Paso.firmas.index) {
      d
        ..tesorero = tesorero.text.trim()
        ..anciano = anciano.text.trim()
        ..anotarFirmantes(almacen.usuario);
    }
    if (hasta > _Paso.reparto.index) {
      l.conceptos.firstWhere((c) => c.id == _ofrenda.id)
        ..campo = leerPorcentaje(campo.text)!
        ..mundial = leerPorcentaje(mundial.text)!
        ..radio = leerPorcentaje(radio.text)!
        ..otros = {for (final x in destinos) x.nombre: leerPorcentaje(x.valor.text)!};
      l.tasaImpuesto = leerPorcentaje(impuesto.text)!;
    }
    if (hasta > _Paso.departamentos.index) {
      final antes = {for (final x in l.departamentos) x.id: x};
      l.departamentos = [
        antes[idGastosGenerales]!,
        for (final x in departamentos)
          (antes[x.id] ?? Departamento(id: x.id, nombre: x.nombre))
            ..nombre = x.nombre
            ..porcentaje = leerPorcentaje(x.valor.text)!,
      ];
      l.enlazarConstruccion();
    }
    if (hasta > _Paso.saldos.index) {
      l.cuentas = [
        for (final x in cuentas)
          Cuenta(
            id: x.id,
            nombre: x.nombre,
            tipo: x.tipo,
            inicial: leerMonto(x.valor.text) ?? 0,
          ),
      ];
      l.pendienteAnterior = leerMonto(pendiente.text) ?? 0;
      // Todo el dinero queda asignado: así el libro empieza cuadrado.
      l.departamentos.firstWhere((x) => x.id == idGastosGenerales).inicial = _propio;
    }
  }

  /// La radio es de un campo: se propone su porcentaje mientras nadie haya escrito otro.
  void _campoElegido() {
    if (!_radioEscrita) radio.text = _numero(radioSugerida(asociacion.text));
    _ver();
  }

  Future<void> _terminar(int hasta, {bool completa = false}) async {
    if (_ocupado) return;
    setState(() => _ocupado = true);
    FocusScope.of(context).unfocus();
    final mensajes = ScaffoldMessenger.of(context);
    try {
      await almacen.empezar((d) => _aplicar(d, hasta));
      if (completa) {
        mensajes.showSnackBar(
          SnackBar(content: Text(tr('Todo listo. Toque + para registrar el primer sobre.'))),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _ocupado = false);
      aviso(context, tr('No se guardó: {0}', [mensajeError(e)]));
    }
  }

  /// Agrega una línea, o cambia o quita [linea].
  Future<void> _editar(List<_Linea> lista, {_Linea? linea}) async {
    final deCuenta = identical(lista, cuentas);
    // Un concepto de ingreso va directo a este departamento.
    final deDestino = identical(lista, destinos);
    final fijo = !deCuenta && !deDestino && _l.conceptos.any((c) => c.deptoId == linea?.id);
    final r = await showDialog<(String, String)>(
      context: context,
      builder: (_) => _DialogoLinea(
        titulo: deCuenta
            ? tr('Cuenta')
            : deDestino
            ? tr('Destino')
            : tr('Departamento'),
        nombre: linea?.rotulo ?? '',
        tipo: deCuenta ? linea?.tipo ?? 'Cuenta corriente' : null,
        usados: {
          if (deDestino)
            for (final x in ['Asociación / Misión', 'Misión Mundial', 'Radio Amanecer']) normal(trDato(x))
          else if (!deCuenta)
            normal(_generalesRotulo),
          for (final x in lista)
            if (x != linea) normal(x.rotulo),
        },
        quitar: linea != null && (deDestino || lista.length > 1) && !fijo,
      ),
    );
    if (r == null || !mounted) return;
    final (nombre, tipo) = r;
    setState(() {
      if (nombre.isEmpty) {
        lista.remove(linea);
      } else if (linea == null) {
        lista.add(_Linea(nuevoId(), nombre, _c(''), tipo));
      } else {
        // Sin cambios se conserva el nombre de fábrica, que sí se traduce.
        if (nombre != linea.rotulo) linea.nombre = nombre;
        linea.tipo = tipo;
      }
    });
  }

  String get _generalesRotulo =>
      _l.departamentos.firstWhere((d) => d.id == idGastosGenerales).rotulo;

  void _ir(int i) {
    FocusScope.of(context).unfocus();
    setState(() => _paso = _Paso.values[i]);
  }

  void _seguir() {
    final error = _error(_paso);
    if (error != null) {
      aviso(context, error);
    } else if (_paso.index == _Paso.values.length - 1) {
      _terminar(_Paso.values.length, completa: true);
    } else {
      ScaffoldMessenger.of(context).removeCurrentSnackBar();
      _ir(_paso.index + 1);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _paso == _Paso.portada,
    onPopInvokedWithResult: (cerrada, _) {
      if (!cerrada && !_ocupado) _ir(_paso.index - 1);
    },
    child: Aparecer(_paso, child: _paso == _Paso.portada ? _portada(context) : _formulario(context)),
  );

  Widget _portada(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Marca.de(context).azul,
        body: CustomScrollView(
          slivers: [
            SliverFillRemaining(
              hasScrollBody: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: margen(context, lado: 20, arriba: 20, abajo: 28),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(children: [MarcaApp(tamano: 44), Spacer(), _BotonIdioma()]),
                          const SizedBox(height: 48),
                          Text(
                            nombreApp,
                            style: t.displayMedium?.copyWith(
                              color: Colors.white,
                              fontFamily: Marca.de(context).cifras,
                              height: 1.05,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            tr(
                              'Lleve los sobres, los gastos y los informes de su iglesia. '
                              'Todo se guarda en este dispositivo, sin internet.',
                            ),
                            style: t.bodyMedium?.copyWith(color: suaveEnAzul),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const BarraDosColores(0.55, alto: 44),
                  Padding(
                    padding: margen(context, lado: 20, arriba: 28, abajo: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: Marca.de(context).azul,
                          ),
                          onPressed: _ocupado ? null : _seguir,
                          child: Text(tr('Configurar mi iglesia')),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          tr('Cinco pasos cortos. Después puede cambiarlo todo'),
                          textAlign: TextAlign.center,
                          style: t.bodySmall?.copyWith(color: suaveEnAzul),
                        ),
                        const SizedBox(height: 16),
                        _enlace(
                          tr('Ya usaba la app: importar un respaldo'),
                          () => restaurarDeArchivo(context),
                          subrayado: true,
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Center(
                        child: _enlace(tr('Saltar y configurar después'), () => _terminar(0)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Opción secundaria sobre el azul.
  Widget _enlace(String texto, VoidCallback alTocar, {bool subrayado = false}) => TextButton(
    style: TextButton.styleFrom(
      foregroundColor: Colors.white,
      textStyle: Theme.of(context).textTheme.bodyMedium,
    ),
    onPressed: _ocupado ? null : alTocar,
    child: Text(
      texto,
      textAlign: TextAlign.center,
      style: subrayado
          ? const TextStyle(decoration: TextDecoration.underline, decorationColor: Colors.white)
          : null,
    ),
  );

  Widget _formulario(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final n = _paso.index;
    final total = _Paso.values.length - 1;
    final (titulo, ayuda, campos) = switch (_paso) {
      _Paso.iglesia => _iglesia(),
      _Paso.firmas => _firmas(),
      _Paso.reparto => _reparto(),
      _Paso.departamentos => _departamentos(),
      _ => _saldos(),
    };
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: tr('Atrás'),
          icon: const Icono(Iconos.atras),
          onPressed: _ocupado ? null : () => _ir(n - 1),
        ),
        title: Text(tr('Paso {0} de {1}', [n, total])),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(4),
          child: ExcludeSemantics(
            child: Deslizar(n / total, (v) => LinearProgressIndicator(value: v, minHeight: 4)),
          ),
        ),
      ),
      body: CuerpoFormulario(
        key: ValueKey(_paso), // Cada paso empieza arriba.
        campos: [
          const SizedBox(height: 12),
          Semantics(header: true, child: Text(titulo, style: t.headlineSmall)),
          const SizedBox(height: 6),
          Text(ayuda),
          const SizedBox(height: 20),
          ...campos,
        ],
        pie: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FilledButton(
              onPressed: _ocupado ? null : _seguir,
              child: Text(n == total ? tr('Terminar') : tr('Continuar')),
            ),
            const SizedBox(height: 4),
            Center(
              child: TextButton(
                // Lo escrito en este paso también se guarda, si está bien.
                onPressed: _ocupado ? null : () => _terminar(_error(_paso) == null ? n + 1 : n),
                child: Text(tr('Saltar')),
              ),
            ),
          ],
        ),
      ),
    );
  }

  (String, String, List<Widget>) _iglesia() => (
    tr('Su iglesia'),
    tr('Estos datos encabezan los informes y los recibos. Solo el nombre es obligatorio.'),
    [
      Campo(tr('Nombre de la iglesia local'), iglesia),
      Pareja(
        Campo(tr('Distrito'), distrito),
        Campo(tr('Zona'), zona, teclado: TextInputType.number),
        flexUno: 2,
      ),
      SelectorCampo(asociacion, alCambiar: _campoElegido),
      Text(
        tr('Otros aspectos del perfil se pueden agregar luego en Iglesia > Editar.'),
        style: Theme.of(context).textTheme.bodySmall,
      ),
    ],
  );

  (String, String, List<Widget>) _firmas() => (
    tr('Quiénes firman'),
    tr('El tesorero y el primer anciano firman todos los informes. Puede dejarlos en blanco por ahora.'),
    [Campo(tr('Tesorero o tesorera'), tesorero), Campo(tr('Primer anciano'), anciano)],
  );

  Widget _fila(
    String nombre,
    TextEditingController c, {
    String? nota,
    double ancho = 84,
    VoidCallback? alTocar,
  }) => Renglon(
    nombre,
    nota: nota,
    cola: CampoMonto(nombre, c, ancho: ancho, alCambiar: _ver),
    alTocar: alTocar,
  );

  Widget _agregar(String texto, VoidCallback alTocar) =>
      Renglon(texto, icono: Iconos.agregar, cola: const SizedBox.shrink(), alTocar: alTocar);

  Widget _resultado(String nombre, String valor, {bool mal = false}) => Renglon(
    nombre,
    fuerte: true,
    cola: Text(
      valor,
      style: Theme.of(context).textTheme.titleMedium?.copyWith(
        color: mal ? Theme.of(context).colorScheme.error : null,
      ),
    ),
  );

  (String, String, List<Widget>) _reparto() => (
    tr('Cómo se reparte la ofrenda'),
    tr('El diezmo va completo al campo. Estos son los porcentajes de la ofrenda; confírmelos con su campo.'),
    [
      Grupo([
        _fila(tr('% Asociación / Misión'), campo),
        _fila(tr('% Misión Mundial'), mundial),
        Renglon(
          tr('% Radio Amanecer'),
          cola: CampoMonto(
            tr('% Radio Amanecer'),
            radio,
            ancho: 84,
            alCambiar: () {
              _radioEscrita = true;
              _ver();
            },
          ),
        ),
        for (final x in destinos)
          _fila(x.nombre, x.valor, alTocar: () => _editar(destinos, linea: x)),
        _agregar(tr('Agregar otro destino'), () => _editar(destinos)),
        _resultado(tr('Se queda en la iglesia'), pct(_local), mal: _local < -0.000001),
      ]),
      Titulo(tr('Impuesto bancario')),
      Grupo([
        _fila(tr('% del impuesto'), impuesto, nota: tr('Cheques y transferencias')),
      ]),
    ],
  );

  (String, String, List<Widget>) _departamentos() => (
    tr('Los departamentos'),
    tr('Qué porcentaje recibe cada uno de lo que se queda en la iglesia. Lo que sobra va a gastos generales. Toque un nombre para cambiarlo o quitarlo.'),
    [
      Grupo([
        for (final x in departamentos)
          _fila(x.rotulo, x.valor, alTocar: () => _editar(departamentos, linea: x)),
        _agregar(tr('Agregar departamento'), () => _editar(departamentos)),
        if (!departamentos.any((x) => x.id == idConstruccion))
          Renglon(
            tr('Abrir un fondo de Construcción'),
            icono: Iconos.agregar,
            nota: tr('Solo mientras la iglesia construye. Recibe lo de pro-templo'),
            cola: const SizedBox.shrink(),
            alTocar: () => setState(
              () => departamentos.add(_Linea(idConstruccion, 'Construcción', _c('0'))),
            ),
          ),
        _resultado(
          _generalesRotulo,
          pct(_generales),
          mal: _generales < -0.000001,
        ),
      ]),
    ],
  );

  (String, String, List<Widget>) _saldos() => (
    tr('Con cuánto empieza'),
    tr('El dinero que había al 1 de enero de {0}. Si no lo tiene a mano, déjelo en blanco y complételo después en Iglesia > Reglas del libro. Toque un nombre para cambiarlo o quitarlo.', [_l.anio]),
    [
      Grupo([
        for (final x in cuentas)
          _fila(
            x.rotulo,
            x.valor,
            nota: trDato(x.tipo),
            ancho: 124,
            alTocar: () => _editar(cuentas, linea: x),
          ),
        for (final (id, nombre) in cuentasSugeridas)
          if (!cuentas.any((x) => x.id == id || normal(x.rotulo) == normal(nombre)))
            _agregar(
              tr('Agregar {0}', [nombre]),
              () => setState(() => cuentas.add(_Linea(id, nombre, _c(''), 'Cuenta corriente'))),
            ),
        _agregar(tr('Agregar otra cuenta o caja'), () => _editar(cuentas)),
      ]),
      Titulo(tr('De ese dinero')),
      Grupo([
        _fila(
          tr('Por remitir de {0}', [_l.anio - 1]),
          pendiente,
          nota: tr('Lo que quedó sin enviar al campo'),
          ancho: 124,
        ),
        _resultado(tr('De la iglesia'), cifra(_propio), mal: _propio < 0),
      ]),
      Text(
        tr('Lo de la iglesia se anota en gastos generales. Después puede repartirlo entre los departamentos.'),
        style: Theme.of(context).textTheme.bodySmall,
      ),
    ],
  );
}

/// Devuelve el nombre y el tipo; un nombre vacío quiere decir quitar.
class _DialogoLinea extends StatefulWidget {
  const _DialogoLinea({
    required this.titulo,
    required this.nombre,
    required this.tipo,
    required this.usados,
    required this.quitar,
  });
  final String titulo;
  final String nombre;
  final String? tipo;
  final Set<String> usados;
  final bool quitar;
  @override
  State<_DialogoLinea> createState() => _DialogoLineaState();
}

class _DialogoLineaState extends State<_DialogoLinea> {
  late final _nombre = TextEditingController(text: widget.nombre);
  late String _tipo = widget.tipo ?? '';

  @override
  void dispose() {
    _nombre.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final texto = _nombre.text.trim();
    final repetido = widget.usados.contains(normal(texto));
    return AlertDialog(
      scrollable: true,
      title: Text(widget.titulo),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Campo(
            tr('Nombre'),
            _nombre,
            enfocar: true,
            nota: repetido ? tr('Nombre ya registrado') : null,
            alCambiar: (_) => setState(() {}),
          ),
          if (widget.tipo != null)
            Selector(
              etiqueta: tr('Tipo'),
              valor: _tipo,
              opciones: {for (final x in tiposCuenta) x: trDato(x)},
              alCambiar: (v) => setState(() => _tipo = v),
            ),
          if (widget.quitar)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                onPressed: () => Navigator.pop(context, ('', _tipo)),
                child: Text(tr('Quitar')),
              ),
            ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('Cancelar'))),
        FilledButton(
          onPressed: texto.isEmpty || repetido ? null : () => Navigator.pop(context, (texto, _tipo)),
          child: Text(tr('Guardar')),
        ),
      ],
    );
  }
}

/// Globo y siglas del idioma en uso. Al tocarlo se elige otro.
class _BotonIdioma extends StatelessWidget {
  const _BotonIdioma();

  @override
  Widget build(BuildContext context) {
    final tema = TemaActual.de(context);
    return PopupMenuButton<Idioma>(
      tooltip: tr('Idioma'),
      initialValue: idioma,
      onSelected: (i) async {
        try {
          await tema.elegirIdioma(i);
        } catch (_) {
          // Se aplica igual; puede elegirlo de nuevo en Aplicación.
        }
        avisos.actualizar();
      },
      itemBuilder: (_) => [
        for (final i in Idioma.values) PopupMenuItem(value: i, child: Text(i.nombre)),
      ],
      child: Semantics(
        label: idioma.nombre,
        excludeSemantics: true,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              const Icono(Iconos.globo, tamano: 20, color: Colors.white),
              const SizedBox(width: 6),
              Text(
                idioma.name.toUpperCase(),
                style: Theme.of(context).textTheme.titleSmall?.copyWith(color: Colors.white),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
