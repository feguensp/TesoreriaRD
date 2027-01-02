// Modelos de datos. El dinero se guarda en centavos (int) para evitar errores de redondeo.
import 'formato.dart';
import 'idioma.dart';

List<String> get meses => segun(
  es: const [
    'Enero', 'Febrero', 'Marzo', 'Abril', 'Mayo', 'Junio',
    'Julio', 'Agosto', 'Septiembre', 'Octubre', 'Noviembre', 'Diciembre',
  ],
  en: const [
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December',
  ],
  fr: const [
    'Janvier', 'Février', 'Mars', 'Avril', 'Mai', 'Juin',
    'Juillet', 'Août', 'Septembre', 'Octobre', 'Novembre', 'Décembre',
  ],
);

const List<String> metodosPago = [
  'Efectivo', 'Cheque', 'Transferencia', 'Depósito', 'Tarjeta débito',
];

const String idGastosGenerales = 'gg';
const String idRemesa = 'remesa';
const String idDiezmo = 'diezmo';

/// Conceptos que todo sobre trae ya puestos. Los demás se agregan, en el orden del libro.
const conceptosFijos = [idDiezmo, 'ofrenda'];
const String idDesignada = 'designada';
const String idProTemplo = 'protemplo';

/// Fondo temporal: solo existe mientras la iglesia construye.
const String idConstruccion = 'construccion';

int _contador = 0;
String nuevoId() {
  _contador++;
  return '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}-$_contador';
}

String fechaIso(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime _fecha(Object? v) => DateTime.parse(v as String);
DateTime? _fechaOpc(Object? v) =>
    (v is String && v.isNotEmpty) ? DateTime.parse(v) : null;
String _s(Object? v) => v is String ? v : '';
int _i(Object? v) => v is num ? v.round() : 0;
int? _iOpc(Object? v) => v is num ? v.round() : null;
double _d(Object? v) => v is num ? v.toDouble() : 0.0;

List<T> _lista<T>(Object? v, T Function(Map<String, dynamic>) f) => v is List
    ? v.map((e) => f(Map<String, dynamic>.from(e as Map))).toList()
    : <T>[];

/// Nombres de fábrica de libros anteriores, por identificador.
const _nombresAnteriores = {
  idConstruccion: 'Construcción',
  'tesoreria': 'Tesorería / Mayordomía',
  'otro': 'Banco (otro)',
  'cat13': 'Ofrendas de predicadores / honorarios',
};

/// Nombre de fábrica de cada cuenta, concepto, departamento y categoría.
final Set<(String, String)> _deFabrica = () {
  final l = Datos.inicial().libro;
  return {
    for (final x in l.cuentas) (x.id, x.nombre),
    for (final x in l.conceptos) (x.id, x.nombre),
    for (final x in l.departamentos) (x.id, x.nombre),
    for (final x in l.categorias) (x.id, x.nombre),
    for (final x in _nombresAnteriores.entries) (x.key, x.value),
  };
}();

/// Solo se traducen los nombres de fábrica. Lo que la persona agregó o cambió se muestra como lo
/// escribió, aunque coincida con otro texto de la app.
String rotuloDe(String id, String nombre) =>
    _deFabrica.contains((id, nombre)) ? trDato(nombre) : nombre;

/// Cuentas frecuentes que se ofrecen al agregar una. Son nombres propios: no se traducen.
const cuentasSugeridas = [
  ('reservas', 'Banreservas'),
  ('fiduciaria', 'Asociación Fiduciaria Dominicana de los Adventistas'),
];

/// Tipos de cuenta que se pueden elegir. El efectivo es la caja; los demás funcionan como banco.
const tiposBanco = ['Cuenta de ahorro', 'Cuenta corriente', 'Cuenta de inversión'];
const tiposCuenta = ['Efectivo', ...tiposBanco];

class Cuenta {
  Cuenta({required this.id, required this.nombre, required this.tipo, this.inicial = 0});
  String id;
  String nombre;
  String tipo; // Uno de [tiposCuenta], o 'Banco' en los libros de la versión 1.0.0
  int inicial;
  String get rotulo => rotuloDe(id, nombre);
  bool get sinTipo => tipo == 'Banco';
  bool get esBanco => sinTipo || tiposBanco.contains(tipo);

  Map<String, dynamic> toJson() =>
      {'id': id, 'nombre': nombre, 'tipo': tipo, 'inicial': inicial};
  factory Cuenta.fromJson(Map<String, dynamic> j) => Cuenta(
      id: _s(j['id']), nombre: _s(j['nombre']), tipo: _s(j['tipo']), inicial: _i(j['inicial']));
}

class Concepto {
  Concepto({
    required this.id,
    required this.nombre,
    this.campo = 0,
    this.mundial = 0,
    this.radio = 0,
    this.deptoId = '',
    this.color = '',
    Map<String, double>? otros,
  }) : otros = otros ?? {};
  String id;
  String nombre;
  double campo; // fracción 0..1 para la Asociación/Misión
  double mundial;
  double radio;

  /// Otros destinos fuera de la iglesia, por nombre. Se envían con la remesa.
  Map<String, double> otros;
  String deptoId; // departamento por defecto ('' = se distribuye)
  String color; // '' = el que propone la app
  String get rotulo => rotuloDe(id, nombre);
  double get externo => otros.values.fold(campo + mundial + radio, (a, v) => a + v);
  double get local => 1 - externo;
  bool get partesValidas => [campo, mundial, radio, ...otros.values].every((v) => v.isFinite && v >= 0);

  Map<String, dynamic> toJson() => {
        'id': id, 'nombre': nombre, 'campo': campo,
        'mundial': mundial, 'radio': radio, 'depto': deptoId,
        if (otros.isNotEmpty) 'otros': {...otros},
        if (color.isNotEmpty) 'color': color,
      };
  factory Concepto.fromJson(Map<String, dynamic> j) => Concepto(
      id: _s(j['id']), nombre: _s(j['nombre']), campo: _d(j['campo']),
      mundial: _d(j['mundial']), radio: _d(j['radio']), deptoId: _s(j['depto']),
      color: _s(j['color']),
      otros: {
        if (j['otros'] case final Map m)
          for (final e in m.entries) '${e.key}': _d(e.value),
      });
}

class Departamento {
  Departamento({
    required this.id,
    required this.nombre,
    this.metodo = 'Porcentaje',
    this.porcentaje = 0,
    this.partida = 0,
    this.inicial = 0,
    this.director = '',
  });
  String id;
  String nombre;
  String metodo; // 'Porcentaje' o 'Partida'
  double porcentaje;
  int partida; // monto anual
  int inicial;
  String director;
  String get rotulo => rotuloDe(id, nombre);

  Map<String, dynamic> toJson() => {
        'id': id, 'nombre': nombre, 'metodo': metodo, 'porcentaje': porcentaje,
        'partida': partida, 'inicial': inicial, 'director': director,
      };
  factory Departamento.fromJson(Map<String, dynamic> j) => Departamento(
      id: _s(j['id']), nombre: _s(j['nombre']), metodo: _s(j['metodo']),
      porcentaje: _d(j['porcentaje']), partida: _i(j['partida']),
      inicial: _i(j['inicial']), director: _s(j['director']));
}

class Categoria {
  Categoria({required this.id, required this.nombre, this.icono = '', this.color = ''});
  String id;
  String nombre;
  String icono; // '' = el que propone la app
  String color;

  /// Nombre para mostrar: los de fábrica se traducen.
  String get rotulo => rotuloDe(id, nombre);
  Map<String, dynamic> toJson() => {
        'id': id, 'nombre': nombre,
        if (icono.isNotEmpty) 'icono': icono,
        if (color.isNotEmpty) 'color': color,
      };
  factory Categoria.fromJson(Map<String, dynamic> j) => Categoria(
      id: _s(j['id']), nombre: _s(j['nombre']), icono: _s(j['icono']), color: _s(j['color']));
}

class Ingreso {
  Ingreso({
    required this.id,
    required this.fecha,
    this.regla,
    this.personaId = '',
    this.sobreId = '',
    this.recibo = '',
    this.aportante = '',
    required this.conceptoId,
    this.deptoId = '',
    required this.cuentaId,
    this.metodo = 'Efectivo',
    required this.monto,
    this.fechaBanco,
    this.nota = '',
  });
  String id;
  DateTime fecha;
  Concepto? regla;
  String personaId;
  String sobreId;
  String recibo;
  String aportante;
  String conceptoId;
  String deptoId;
  String cuentaId;
  String metodo;
  int monto;
  DateTime? fechaBanco;
  String nota;

  Map<String, dynamic> toJson() {
    final b = fechaBanco;
    return {
      'id': id, 'fecha': fechaIso(fecha), 'regla': regla?.toJson(), 'personaId': personaId, 'sobreId': sobreId, 'recibo': recibo, 'aportante': aportante,
      'concepto': conceptoId, 'depto': deptoId, 'cuenta': cuentaId, 'metodo': metodo,
      'monto': monto, 'fechaBanco': b == null ? '' : fechaIso(b), 'nota': nota,
    };
  }

  factory Ingreso.fromJson(Map<String, dynamic> j) => Ingreso(
      id: _s(j['id']), fecha: _fecha(j['fecha']), regla: j['regla'] == null ? null : Concepto.fromJson(j['regla'] as Map<String,dynamic>),
      personaId: _s(j['personaId']), sobreId: _s(j['sobreId']), recibo: _s(j['recibo']),
      aportante: _s(j['aportante']), conceptoId: _s(j['concepto']), deptoId: _s(j['depto']),
      cuentaId: _s(j['cuenta']), metodo: _s(j['metodo']), monto: _i(j['monto']),
      fechaBanco: _fechaOpc(j['fechaBanco']), nota: _s(j['nota']));
}

class Egreso {
  Egreso({
    required this.id,
    required this.fecha,
    this.comprobante = '',
    this.beneficiario = '',
    this.descripcion = '',
    required this.categoriaId,
    this.deptoId = '',
    required this.cuentaId,
    this.metodo = 'Efectivo',
    required this.monto,
    this.tasaAplicada,
    this.exento = false,
    this.voto = '',
    this.ncf = '',
    this.soporte = '',
    this.soporteNombre = '',
    this.fechaBanco,
  });
  String id;
  DateTime fecha;
  String comprobante;
  String beneficiario;
  String descripcion;
  String categoriaId;
  String deptoId;
  String cuentaId;
  String metodo;
  int monto;
  double? tasaAplicada;
  bool exento;
  String voto;
  String ncf;
  String soporte; // factura o foto: referencia a un adjunto
  String soporteNombre;
  DateTime? fechaBanco;

  Map<String, dynamic> toJson() {
    final b = fechaBanco;
    return {
      'id': id, 'fecha': fechaIso(fecha), 'comprobante': comprobante,
      'beneficiario': beneficiario, 'descripcion': descripcion, 'categoria': categoriaId,
      'depto': deptoId, 'cuenta': cuentaId, 'metodo': metodo, 'monto': monto,
      'tasaAplicada': tasaAplicada, 'exento': exento, 'voto': voto, 'ncf': ncf,
      'soporte': soporte, 'soporteNombre': soporteNombre,
      'fechaBanco': b == null ? '' : fechaIso(b),
    };
  }

  factory Egreso.fromJson(Map<String, dynamic> j) => Egreso(
      id: _s(j['id']), fecha: _fecha(j['fecha']), comprobante: _s(j['comprobante']),
      beneficiario: _s(j['beneficiario']), descripcion: _s(j['descripcion']),
      categoriaId: _s(j['categoria']), deptoId: _s(j['depto']), cuentaId: _s(j['cuenta']),
      metodo: _s(j['metodo']), monto: _i(j['monto']), tasaAplicada: (j['tasaAplicada'] as num?)?.toDouble(), exento: j['exento'] == true,
      voto: _s(j['voto']), ncf: _s(j['ncf']), soporte: _s(j['soporte']),
      soporteNombre: _s(j['soporteNombre']), fechaBanco: _fechaOpc(j['fechaBanco']));
}

class TrasladoDepto {
  TrasladoDepto({
    required this.id,
    required this.fecha,
    required this.desdeId,
    required this.haciaId,
    required this.monto,
    this.motivo = '',
    this.voto = '',
  });
  String id;
  DateTime fecha;
  String desdeId;
  String haciaId;
  int monto;
  String motivo;
  String voto;

  Map<String, dynamic> toJson() => {
        'id': id, 'fecha': fechaIso(fecha), 'desde': desdeId, 'hacia': haciaId,
        'monto': monto, 'motivo': motivo, 'voto': voto,
      };
  factory TrasladoDepto.fromJson(Map<String, dynamic> j) => TrasladoDepto(
      id: _s(j['id']), fecha: _fecha(j['fecha']), desdeId: _s(j['desde']),
      haciaId: _s(j['hacia']), monto: _i(j['monto']), motivo: _s(j['motivo']), voto: _s(j['voto']));
}

class TrasladoCuenta {
  TrasladoCuenta({
    required this.id,
    required this.fecha,
    required this.desdeId,
    required this.haciaId,
    required this.monto,
    this.referencia = '',
    this.descripcion = '',
    this.fechaBanco,
  });
  String id;
  DateTime fecha;
  String desdeId;
  String haciaId;
  int monto;
  String referencia;
  String descripcion;
  DateTime? fechaBanco;

  Map<String, dynamic> toJson() {
    final b = fechaBanco;
    return {
      'id': id, 'fecha': fechaIso(fecha), 'desde': desdeId, 'hacia': haciaId,
      'monto': monto, 'referencia': referencia, 'descripcion': descripcion,
      'fechaBanco': b == null ? '' : fechaIso(b),
    };
  }

  factory TrasladoCuenta.fromJson(Map<String, dynamic> j) => TrasladoCuenta(
      id: _s(j['id']), fecha: _fecha(j['fecha']), desdeId: _s(j['desde']),
      haciaId: _s(j['hacia']), monto: _i(j['monto']), referencia: _s(j['referencia']),
      descripcion: _s(j['descripcion']), fechaBanco: _fechaOpc(j['fechaBanco']));
}

/// Saldo del estado de cuenta de un mes.
class Extracto {
  Extracto({required this.cuentaId, required this.mes, this.saldo, this.ajuste = 0});
  String cuentaId;
  int mes;
  int? saldo;
  int ajuste;
  Map<String, dynamic> toJson() =>
      {'cuenta': cuentaId, 'mes': mes, 'saldo': saldo, 'ajuste': ajuste};
  factory Extracto.fromJson(Map<String, dynamic> j) => Extracto(
      cuentaId: _s(j['cuenta']), mes: _i(j['mes']), saldo: _iOpc(j['saldo']), ajuste: _i(j['ajuste']));
}

/// Partida en tránsito que viene del año anterior. monto > 0 depósito, < 0 pago.
class Transito {
  Transito({
    required this.id,
    required this.fecha,
    required this.cuentaId,
    required this.monto,
    this.descripcion = '',
    this.fechaBanco,
  });
  String id;
  DateTime fecha;
  String cuentaId;
  int monto;
  String descripcion;
  DateTime? fechaBanco;

  Map<String, dynamic> toJson() {
    final b = fechaBanco;
    return {
      'id': id, 'fecha': fechaIso(fecha), 'cuenta': cuentaId, 'monto': monto,
      'descripcion': descripcion, 'fechaBanco': b == null ? '' : fechaIso(b),
    };
  }

  factory Transito.fromJson(Map<String, dynamic> j) => Transito(
      id: _s(j['id']), fecha: _fecha(j['fecha']), cuentaId: _s(j['cuenta']),
      monto: _i(j['monto']), descripcion: _s(j['descripcion']),
      fechaBanco: _fechaOpc(j['fechaBanco']));
}

const List<int> denominaciones = [2000, 1000, 500, 200, 100, 50, 25, 10, 5, 1];

class Conteo {
  Conteo({
    required this.id,
    required this.fecha,
    Map<int, int>? cantidades,
    this.transferencia = 0,
    this.cheques = 0,
    this.testigo = '',
  }) : cantidades = cantidades ?? <int, int>{};
  String id;
  DateTime fecha;
  Map<int, int> cantidades;
  int transferencia;
  int cheques;
  String testigo; // segunda persona que contó

  int get efectivo {
    var t = 0;
    for (final d in denominaciones) {
      t += d * 100 * (cantidades[d] ?? 0);
    }
    return t;
  }

  int get total => efectivo + transferencia + cheques;

  Map<String, dynamic> toJson() => {
        'id': id, 'fecha': fechaIso(fecha),
        'cantidades': cantidades.map((k, v) => MapEntry('$k', v)),
        'transferencia': transferencia, 'cheques': cheques, 'testigo': testigo,
      };

  factory Conteo.fromJson(Map<String, dynamic> j) {
    final c = <int, int>{};
    final m = j['cantidades'];
    if (m is Map) {
      m.forEach((k, v) => c[int.parse('$k')] = _i(v));
    }
    return Conteo(
        id: _s(j['id']), fecha: _fecha(j['fecha']), cantidades: c,
        transferencia: _i(j['transferencia']), cheques: _i(j['cheques']),
        testigo: _s(j['testigo']));
  }
}

/// Un año contable completo.
class Libro {
  Libro({
    required this.anio,
    this.tasaImpuesto = 0.002,
    this.pendienteAnterior = 0,
    List<Cuenta>? cuentas,
    List<Concepto>? conceptos,
    List<Departamento>? departamentos,
    List<Categoria>? categorias,
    List<Ingreso>? ingresos,
    List<Egreso>? egresos,
    List<TrasladoDepto>? trasladosDepto,
    List<TrasladoCuenta>? trasladosCuenta,
    List<Extracto>? extractos,
    List<Transito>? transito,
    List<Conteo>? conteos,
  })  : cuentas = cuentas ?? [],
        conceptos = conceptos ?? [],
        departamentos = departamentos ?? [],
        categorias = categorias ?? [],
        ingresos = ingresos ?? [],
        egresos = egresos ?? [],
        trasladosDepto = trasladosDepto ?? [],
        trasladosCuenta = trasladosCuenta ?? [],
        extractos = extractos ?? [],
        transito = transito ?? [],
        conteos = conteos ?? [];

  int anio;
  double tasaImpuesto;
  int pendienteAnterior;
  List<Cuenta> cuentas;
  List<Concepto> conceptos;
  List<Departamento> departamentos;
  List<Categoria> categorias;
  List<Ingreso> ingresos;
  List<Egreso> egresos;
  List<TrasladoDepto> trasladosDepto;
  List<TrasladoCuenta> trasladosCuenta;
  List<Extracto> extractos;
  List<Transito> transito;
  List<Conteo> conteos;

  // Los respaldos antiguos no distinguen sobres coincidentes.
  List<Ingreso> lineasSobre(Ingreso i) => i.sobreId.isEmpty
      ? [i]
      : ingresos.where((x) => x.sobreId == i.sobreId).toList();

  bool ambiguo(Ingreso i) => i.sobreId.isEmpty && ingresos.any((x) =>
      x.id != i.id && x.sobreId.isEmpty && x.recibo == i.recibo &&
      x.fecha == i.fecha && x.aportante == i.aportante);

  /// Otros sobres con el mismo número. «1» y «0001» son el mismo recibo.
  List<Ingreso> recibosRepetidos(String recibo, [Set<String> excepto = const {}]) {
    String clave(String r) {
      final n = limpiarRecibo(r);
      return int.tryParse(n)?.toString() ?? n.toLowerCase();
    }

    final buscado = clave(recibo);
    if (buscado.isEmpty) return [];
    return ingresos.where((i) => !excepto.contains(i.id) && clave(i.recibo) == buscado).toList();
  }

  /// Una ofrenda designada sin destino se reparte por porcentaje entre los departamentos.
  bool designadaSinDestino(String conceptoId, String deptoId) =>
      conceptoId == idDesignada &&
      deptoId.isEmpty &&
      conceptos.any((c) => c.id == conceptoId && c.deptoId.isEmpty);

  void validarReferencias() {
    if (cuentas.isEmpty || conceptos.isEmpty || !departamentos.any((d)=>d.id==idGastosGenerales) ||
        !categorias.any((c)=>c.id!=idRemesa)) {
      throw FormatException(tr('Año {0}: faltan catálogos contables', [anio]));
    }
    if (!tasaImpuesto.isFinite || tasaImpuesto < 0 || tasaImpuesto > 0.1) {
      throw FormatException(tr('Año {0}: tasa inválida', [anio]));
    }
    final fondos = departamentos.map((d) => d.id).toSet();
    final bancos = cuentas.map((c) => c.id).toSet();
    final tipos = conceptos.map((c) => c.id).toSet();
    final gastos = categorias.map((c) => c.id).toSet();
    void revisar(Set<String> ids, String id, String origen) {
      if (id.isEmpty || !ids.contains(id)) {
        throw FormatException(tr('Año {0}, {1}: referencia inválida «{2}»', [anio, origen, id]));
      }
    }
    for (final i in ingresos) {
      final linea = tr('Recibo {0}, línea {1}', [i.recibo, i.id]);
      final regla = i.regla;
      if (regla != null &&
          (regla.id != i.conceptoId || regla.local < -0.000000001 || !regla.partesValidas)) {
        throw FormatException(tr('{0}: regla inválida', [linea]));
      }
      revisar(tipos, i.conceptoId, linea);
      revisar(bancos, i.cuentaId, linea);
      if (i.deptoId.isNotEmpty) revisar(fondos, i.deptoId, linea);
      final concepto = conceptos.firstWhere((c) => c.id == i.conceptoId);
      if (i.regla != null && i.regla!.deptoId.isNotEmpty) revisar(fondos,i.regla!.deptoId,linea);
      if (concepto.deptoId.isNotEmpty) revisar(fondos, concepto.deptoId, linea);
    }
    for (final c in conceptos) {
      if (!c.partesValidas || c.local < -0.000000001) {
        throw FormatException(tr('Distribución inválida: {0}', [c.rotulo]));
      }
      if (c.deptoId.isNotEmpty) revisar(fondos, c.deptoId, c.nombre);
    }
    for (final e in egresos) {
      final tasa = e.tasaAplicada;
      if (tasa != null && (!tasa.isFinite || tasa < 0 || tasa > 0.1)) {
        throw FormatException(tr('Egreso {0}: tasa inválida', [e.id]));
      }
      revisar(gastos, e.categoriaId, e.id);
      revisar(bancos, e.cuentaId, e.id);
      if (e.deptoId.isNotEmpty) revisar(fondos, e.deptoId, e.id);
    }
    for (final t in trasladosCuenta) {
      revisar(bancos, t.desdeId, t.id);
      revisar(bancos, t.haciaId, t.id);
    }
    for (final t in trasladosDepto) {
      revisar(fondos, t.desdeId, t.id);
      revisar(fondos, t.haciaId, t.id);
    }
    for (final t in transito) { revisar(bancos, t.cuentaId, t.id); }
    for (final e in extractos) { revisar(bancos, e.cuentaId, tr('Extracto {0}', [e.mes])); }
  }

  /// Pro-templo va al fondo de Construcción mientras exista; si no, a gastos generales.
  void enlazarConstruccion() {
    final hay = departamentos.any((d) => d.id == idConstruccion);
    for (final c in conceptos) {
      if (hay && c.id == idProTemplo && c.deptoId == idGastosGenerales) {
        c.deptoId = idConstruccion;
      } else if (!hay && c.deptoId == idConstruccion) {
        c.deptoId = idGastosGenerales;
      }
    }
  }

  bool cuentaEnUso(String id) =>
      cuentas.length <= 1 ||
      cuentas.any((c) => c.id == id && c.inicial != 0) ||
      extractos.any((e) => e.cuentaId == id) ||
      ingresos.any((x) => x.cuentaId == id) ||
      egresos.any((x) => x.cuentaId == id) ||
      transito.any((x) => x.cuentaId == id) ||
      trasladosCuenta.any((x) => x.desdeId == id || x.haciaId == id);

  String nombreCuenta(String id) {
    for (final c in cuentas) {
      if (c.id == id) return c.rotulo;
    }
    return '';
  }

  String nombreConcepto(String id) {
    for (final c in conceptos) {
      if (c.id == id) return c.rotulo;
    }
    return '';
  }

  String nombreDepto(String id) {
    for (final c in departamentos) {
      if (c.id == id) return c.rotulo;
    }
    return '';
  }

  String nombreCategoria(String id) {
    for (final c in categorias) {
      if (c.id == id) return c.rotulo;
    }
    return '';
  }

  Map<String, dynamic> toJson() => {
        'anio': anio,
        'tasaImpuesto': tasaImpuesto,
        'pendienteAnterior': pendienteAnterior,
        'cuentas': cuentas.map((e) => e.toJson()).toList(),
        'conceptos': conceptos.map((e) => e.toJson()).toList(),
        'departamentos': departamentos.map((e) => e.toJson()).toList(),
        'categorias': categorias.map((e) => e.toJson()).toList(),
        'ingresos': ingresos.map((e) => e.toJson()).toList(),
        'egresos': egresos.map((e) => e.toJson()).toList(),
        'trasladosDepto': trasladosDepto.map((e) => e.toJson()).toList(),
        'trasladosCuenta': trasladosCuenta.map((e) => e.toJson()).toList(),
        'extractos': extractos.map((e) => e.toJson()).toList(),
        'transito': transito.map((e) => e.toJson()).toList(),
        'conteos': conteos.map((e) => e.toJson()).toList(),
      };

  factory Libro.fromJson(Map<String, dynamic> j) => Libro(
        anio: _i(j['anio']),
        tasaImpuesto: _d(j['tasaImpuesto']),
        pendienteAnterior: _i(j['pendienteAnterior']),
        cuentas: _lista(j['cuentas'], Cuenta.fromJson),
        conceptos: _lista(j['conceptos'], Concepto.fromJson),
        departamentos: _lista(j['departamentos'], Departamento.fromJson),
        categorias: _lista(j['categorias'], Categoria.fromJson),
        ingresos: _lista(j['ingresos'], Ingreso.fromJson),
        egresos: _lista(j['egresos'], Egreso.fromJson),
        trasladosDepto: _lista(j['trasladosDepto'], TrasladoDepto.fromJson),
        trasladosCuenta: _lista(j['trasladosCuenta'], TrasladoCuenta.fromJson),
        extractos: _lista(j['extractos'], Extracto.fromJson),
        transito: _lista(j['transito'], Transito.fromJson),
        conteos: _lista(j['conteos'], Conteo.fromJson),
      );
}

/// Nombre oficial: primera línea del membrete. No se edita.
const String nombreOficial = 'Iglesia Adventista del Séptimo Día';

/// Campos de la Unión Dominicana: (sigla, nombre). Son nombres propios: no se traducen.
/// El nombre sale en el membrete; quien esté en otro campo escribe el suyo.
const camposConocidos = [
  ('ACD', 'Asociación Central Dominicana'),
  ('ADN', 'Asociación Dominicana del Norte'),
  ('ADE', 'Asociación Dominicana del Este'),
  ('ADS', 'Asociación Dominicana del Sur'),
  ('ADOSE', 'Asociación Dominicana del Sureste'),
  ('ADNE', 'Asociación Dominicana del Nordeste'),
];

/// Parte de la ofrenda para Radio Amanecer: la emisora es de la Asociación Central Dominicana.
double radioSugerida(String campo) => campo.trim() == camposConocidos.first.$2 ? 0.03 : 0;

/// La zona es un número del 1 al 99. Devuelve '' si el texto no lo es.
String leerZona(String texto) {
  final n = RegExp(r'^\d{1,2}$').hasMatch(texto.trim()) ? int.parse(texto.trim()) : 0;
  return n == 0 ? '' : '$n';
}

/// Los libros anteriores guardaban el campo abreviado.
String _campo(String v) => v.trim() == 'ACD' ? 'Asociación Central Dominicana' : v;

class Datos {
  Datos({
    List<Map<String,dynamic>>? registros,
    this.iglesia = '',
    this.distrito = '',
    this.asociacion = '',
    this.tesorero = '',
    this.zona = '',
    this.direccion = '',
    this.telefono = '',
    this.anciano = '',
    this.mayordomia = '',
    this.diacono = '',
    this.auditorLocal = '',
    this.auditorExterno = '',
    this.logo = '',
    required this.activo,
    required this.libros,
    this.ultimoRespaldo,
  }): registros = registros ?? [];
  final List<Map<String,dynamic>> registros;
  String iglesia;
  String distrito;
  String asociacion;
  String tesorero;
  String zona;
  String direccion;
  String telefono;
  String anciano;
  String mayordomia;
  String diacono;
  String auditorLocal;
  String auditorExterno;
  String logo; // imagen de la iglesia local: referencia a un adjunto
  int activo;
  Map<int, Libro> libros;
  DateTime? ultimoRespaldo;

  Libro get libro => libros[activo]!;

  /// Tercera línea del membrete.
  String get ubicacion => [
        if (distrito.trim().isNotEmpty) tr('Distrito {0}', [distrito.trim()]),
        if (zona.isNotEmpty) tr('Zona {0}', [zona]),
        if (asociacion.trim().isNotEmpty) asociacion.trim(),
      ].join(', ');

  /// Cuarta línea del membrete.
  String get contacto =>
      [direccion.trim(), telefono.trim()].where((t) => t.isNotEmpty).join(' | ');

  Map<String, dynamic> toJson() {
    final u = ultimoRespaldo;
    return {
      'registros': registros,
      'iglesia': iglesia,
      'distrito': distrito,
      'asociacion': asociacion,
      'tesorero': tesorero,
      'zona': zona,
      'direccion': direccion,
      'telefono': telefono,
      'anciano': anciano,
      'mayordomia': mayordomia,
      'diacono': diacono,
      'auditorLocal': auditorLocal,
      'auditorExterno': auditorExterno,
      'logo': logo,
      'activo': activo,
      'ultimoRespaldo': u == null ? '' : fechaIso(u),
      'libros': libros.values.map((l) => l.toJson()).toList(),
    };
  }

  factory Datos.fromJson(Map<String, dynamic> j) {
    final libros = <int, Libro>{};
    for (final l in _lista(j['libros'], Libro.fromJson)) {
      libros[l.anio] = l;
    }
    if (libros.isEmpty) {
      throw FormatException(tr('El archivo no contiene ningún año contable.'));
    }
    var activo = _i(j['activo']);
    if (!libros.containsKey(activo)) activo = libros.keys.last;
    return Datos(
      registros: _lista(j['registros'], (r)=> Map<String,dynamic>.from(r)),
      iglesia: _s(j['iglesia']),
      distrito: _s(j['distrito']),
      asociacion: _campo(_s(j['asociacion'])),
      tesorero: _s(j['tesorero']),
      zona: leerZona(_s(j['zona'])),
      direccion: _s(j['direccion']),
      telefono: _s(j['telefono']),
      anciano: _s(j['anciano']),
      mayordomia: _s(j['mayordomia']),
      diacono: _s(j['diacono']),
      auditorLocal: _s(j['auditorLocal']),
      auditorExterno: _s(j['auditorExterno']),
      logo: _s(j['logo']),
      activo: activo,
      libros: libros,
      ultimoRespaldo: _fechaOpc(j['ultimoRespaldo']),
    );
  }

  /// Configuración inicial igual a la del libro de Excel (sin movimientos).
  /// Sin datos de ninguna iglesia: cada una escribe los suyos.
  factory Datos.inicial({int anio = 2027}) {
    Concepto c(String id, String n, [double campo = 0, double mundial = 0, double radio = 0, String depto = '']) =>
        Concepto(id: id, nombre: n, campo: campo, mundial: mundial, radio: radio, deptoId: depto);
    Departamento d(String id, String n, double p) => Departamento(id: id, nombre: n, porcentaje: p);

    const nombresCategorias = [
      'Energía eléctrica', 'Agua y basura', 'Internet y teléfono',
      'Mantenimiento y reparaciones', 'Limpieza y suministros', 'Materiales y papelería',
      'Evangelismo y campañas', 'Ayuda social', 'Transporte y combustible',
      'Alimentación y refrigerios', 'Equipos y mobiliario', 'Construcción',
      'Inscripciones y campamentos', 'Ofrendas para invitados', 'Alquileres',
      'Cargos bancarios', 'Otros gastos', 'Seguro de iglesia', 'Honorarios',
    ];

    final libro = Libro(
      anio: anio,
      cuentas: [
        Cuenta(id: 'caja', nombre: 'Caja General', tipo: 'Efectivo'),
        Cuenta(id: 'chica', nombre: 'Caja Chica', tipo: 'Efectivo'),
        Cuenta(id: 'popular', nombre: 'Banco Popular', tipo: 'Cuenta corriente'),
      ],
      conceptos: [
        c(idDiezmo, 'Diezmo', 1),
        c('ofrenda', 'Ofrenda', 0.2, 0.2),
        c('gratitud', 'Ofrenda de gratitud', 1),
        c('inversion', 'Fondo de Inversión', 0, 0, 0, idGastosGenerales),
        c('especial', 'Ofrenda especial de la Asociación/Misión', 1),
        c(idProTemplo, 'Pro-templo / Construcción', 0, 0, 0, idGastosGenerales),
        c(idDesignada, 'Ofrenda designada a departamento'),
        c('social', 'Ofrenda de acción social', 0, 0, 0, 'dorcas'),
        c('actividades', 'Actividades y ventas departamentales'),
        c('donaciones', 'Donaciones'),
        c('intereses', 'Intereses bancarios', 0, 0, 0, idGastosGenerales),
        c('otros', 'Otros ingresos locales'),
        c('excedente', 'Excedente de ofrenda de gratitud', 0, 0, 0, idGastosGenerales),
        c('mundial13', 'Ofrenda 13er sábado / Misionera mundial', 0, 1),
        c('recoleccion', 'Recolección', 0, 1),
      ],
      departamentos: [
        d(idGastosGenerales, 'Gastos generales', 0),
        d('tesoreria', 'Tesorería', 0.02),
        d('mayordomia', 'Mayordomía', 0.02),
        d('es', 'Escuela Sabática', 0.08),
        d('juvenil', 'Ministerio Juvenil', 0.08),
        d('infantil', 'Ministerio Infantil', 0.07),
        d('mujer', 'Ministerio de la Mujer', 0.04),
        d('personal', 'Ministerio Personal', 0.10),
        d('diacono', 'Diácono / Diaconisa', 0.10),
        d('multimedia', 'Multimedia / Sonido', 0.06),
        d('comunicacion', 'Comunicación', 0.03),
        d('guias', 'Club de Guías Mayores', 0.03),
        d('conquistadores', 'Club de Conquistadores', 0.06),
        d('aventureros', 'Club de Aventureros', 0.04),
        // Sin porcentaje: cada iglesia decide cuánto les asigna.
        d('dorcas', 'Dorcas', 0), // ayuda social
        d('educacion', 'Educación', 0),
        d('salud', 'Salud y Temperancia', 0),
        d('ministerios', 'Otros ministerios', 0.02),
      ],
      categorias: [
        Categoria(id: idRemesa, nombre: 'Remesa a la Asociación/Misión'),
        for (var i = 0; i < nombresCategorias.length; i++)
          Categoria(id: 'cat$i', nombre: nombresCategorias[i]),
      ],
    );

    return Datos(
      iglesia: '',
      distrito: '',
      asociacion: '',
      tesorero: '',
      activo: anio,
      libros: {anio: libro},
    );
  }
}
