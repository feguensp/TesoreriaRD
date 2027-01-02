// Reglas contables (las mismas del libro de Excel). Sin dependencias de Flutter.
import 'idioma.dart';
import 'modelos.dart';

class Reparto {
  const Reparto(this.campo, this.mundial, this.radio, this.local, [this.otros = const {}]);
  final int campo;
  final int mundial;
  final int radio;
  final int local;
  final Map<String, int> otros; // por nombre del destino
  int get aparte => otros.values.fold(0, (a, v) => a + v);

  /// Todo lo que sale de la iglesia con la remesa.
  int get externo => campo + mundial + radio + aparte;
}

class SaldoDepto {
  SaldoDepto(this.depto);
  final Departamento depto;
  int asignado = 0; // porcentaje o partida
  int designado = 0;
  int trasladosNetos = 0;
  int gastos = 0;
  double porcentajeEfectivo = 0;

  int get disponible => depto.inicial + asignado + designado + trasladosNetos;
  int get saldo => disponible - gastos;
  double get usado => disponible > 0 ? gastos / disponible : (gastos > 0 ? 1.0 : 0.0);
  String get estado {
    if (saldo < 0) return 'SOBREGIRADO';
    if (usado >= 0.85) return 'Casi agotado';
    return 'Disponible';
  }
}

class Resumen {
  int ingresos = 0;
  int diezmos = 0;
  int ofrendasYOtros = 0;
  int gastosIglesia = 0;
  int remesado = 0;
  int pendiente = 0;
  int dinero = 0;
  int fondos = 0;
  bool get cuadrado => dinero == pendiente + fondos;
}

class RemesaMes {
  int diezmos = 0;
  int ofrendasCampo = 0;
  int mundial = 0;
  int radio = 0;
  final otros = <String, int>{};
  int remitido = 0;
  int pendienteAcumulado = 0;
  int get total => otros.values.fold(diezmos + ofrendasCampo + mundial + radio, (a, v) => a + v);
}

class Partida {
  Partida({
    required this.id,
    this.fechaBanco,
    required this.fecha,
    required this.monto,
    required this.descripcion,
    required this.marcar,
    this.grupo = '',
    this.referencia = '',
    this.impuesto = 0,
  });
  final String grupo; // sobre al que pertenece: el banco lo muestra como un solo depósito
  final String referencia;
  final int impuesto; // incluido en monto; el banco suele cobrarlo en otra línea
  final String id; // identifica el movimiento de origen, no su posición
  final DateTime? fechaBanco; // posterior al corte, si ya se anotó
  final DateTime fecha;
  final int monto; // > 0 depósito en tránsito, < 0 pago en tránsito
  final String descripcion;
  final void Function(DateTime?) marcar; // anota la fecha en banco
}

class Conciliacion {
  int? estadoCuenta;
  int depositos = 0;
  int pagos = 0;
  int ajuste = 0;
  int libros = 0;
  List<Partida> partidas = [];

  int? get conciliado {
    final s = estadoCuenta;
    return s == null ? null : s + depositos - pagos + ajuste;
  }

  int? get diferencia {
    final c = conciliado;
    return c == null ? null : c - libros;
  }

  String get estado {
    final d = diferencia;
    if (d == null) return 'Pendiente';
    return d == 0 ? 'CONCILIADO' : 'REVISAR';
  }
}

class Calculo {
  Calculo(this.libro);
  final Libro libro;

  bool _hasta(DateTime f, int mes) => f.year == libro.anio && f.month <= mes;
  bool _en(DateTime f, int desde, int hasta) =>
      f.year == libro.anio && f.month >= desde && f.month <= hasta;

  Concepto? concepto(String id) {
    for (final c in libro.conceptos) {
      if (c.id == id) return c;
    }
    return null;
  }

  Cuenta? cuenta(String id) {
    for (final c in libro.cuentas) {
      if (c.id == id) return c;
    }
    return null;
  }

  void fijarReglas() {
    for (final i in libro.ingresos) {
      i.regla ??= Concepto.fromJson(concepto(i.conceptoId)!.toJson());
    }
    for (final e in libro.egresos) {
      e.tasaAplicada ??= cuenta(e.cuentaId)?.esBanco == true ? libro.tasaImpuesto : 0;
    }
  }

  Reparto reparto(Ingreso i) {
    final c = i.regla ?? concepto(i.conceptoId);
    if (c == null) return Reparto(0, 0, 0, i.monto);
    final exactos = [
      for (final v in [c.campo, c.mundial, c.radio, ...c.otros.values]) i.monto * v,
    ];
    final partes = exactos.map((v) => v.round()).toList();
    var local = i.monto - partes.reduce((a,b) => a+b);
    // Mantener los resultados del Excel salvo si los redondeos exceden el ingreso.
    if (local < 0) {
      if (c.externo > 1.000000001) {
        throw StateError(tr('Distribución superior al 100 %: {0}', [c.rotulo]));
      }
      // Cada centavo de más se quita a la parte que más subió al redondear.
      for (; local < 0; local++) {
        var mayor = 0;
        for (var k = 1; k < partes.length; k++) {
          if (partes[k] - exactos[k] >= partes[mayor] - exactos[mayor]) mayor = k;
        }
        partes[mayor]--;
      }
    }
    return Reparto(partes[0], partes[1], partes[2], local, {
      for (final (k, nombre) in c.otros.keys.indexed) nombre: partes[k + 3],
    });
  }

  /// Departamento al que va la parte local ('' = se distribuye por porcentaje).
  String deptoDeIngreso(Ingreso i) {
    final id = i.deptoId.isNotEmpty ? i.deptoId : (i.regla?.deptoId ?? concepto(i.conceptoId)?.deptoId ?? '');
    return libro.departamentos.any((d) => d.id == id) ? id : '';
  }

  bool esRemesa(Egreso e) => e.categoriaId == idRemesa;

  int impuestoDe(String cuentaId, String metodo, int monto, bool exento, {double? tasa}) {
    if (exento) return 0;
    if (metodo != 'Cheque' && metodo != 'Transferencia') return 0;
    if (tasa != null) return (monto * tasa).round();
    final c = cuenta(cuentaId);
    if (c == null || !c.esBanco) return 0;
    return (monto * libro.tasaImpuesto).round();
  }

  int impuesto(Egreso e) => impuestoDe(e.cuentaId, e.metodo, e.monto, e.exento, tasa: e.tasaAplicada);
  int total(Egreso e) => e.monto + impuesto(e);

  String deptoDeEgreso(Egreso e) =>
      libro.departamentos.any((d) => d.id == e.deptoId) ? e.deptoId : idGastosGenerales;

  int saldoCuenta(String id, int mes) {
    var s = cuenta(id)?.inicial ?? 0;
    for (final i in libro.ingresos) {
      if (i.cuentaId == id && _hasta(i.fecha, mes)) s += i.monto;
    }
    for (final e in libro.egresos) {
      if (e.cuentaId == id && _hasta(e.fecha, mes)) s -= total(e);
    }
    for (final t in libro.trasladosCuenta) {
      if (!_hasta(t.fecha, mes)) continue;
      if (t.haciaId == id) s += t.monto;
      if (t.desdeId == id) s -= t.monto;
    }
    return s;
  }

  int totalDinero(int mes) {
    var s = 0;
    for (final c in libro.cuentas) {
      s += saldoCuenta(c.id, mes);
    }
    return s;
  }

  int pendiente(int mes) {
    var s = libro.pendienteAnterior;
    for (final i in libro.ingresos) {
      if (!_hasta(i.fecha, mes)) continue;
      s += reparto(i).externo;
    }
    for (final e in libro.egresos) {
      if (esRemesa(e) && _hasta(e.fecha, mes)) s -= e.monto;
    }
    return s;
  }

  List<SaldoDepto> departamentos(int mes) {
    final mapa = <String, SaldoDepto>{
      for (final d in libro.departamentos) d.id: SaldoDepto(d),
    };
    var sinDesignar = 0;
    for (final i in libro.ingresos) {
      if (!_hasta(i.fecha, mes)) continue;
      final local = reparto(i).local;
      final id = deptoDeIngreso(i);
      if (id.isEmpty) {
        sinDesignar += local;
      } else {
        mapa[id]!.designado += local;
      }
    }

    var repartido = 0;
    var sumaPct = 0.0;
    for (final s in mapa.values) {
      final d = s.depto;
      if (d.id == idGastosGenerales) continue;
      if (d.metodo == 'Partida') {
        s.asignado = (d.partida * mes / 12).round();
      } else {
        s.porcentajeEfectivo = d.porcentaje;
        sumaPct += d.porcentaje;
        s.asignado = (sinDesignar * d.porcentaje).round();
      }
      repartido += s.asignado;
    }
    final gg = mapa[idGastosGenerales];
    if (gg != null) {
      gg.porcentajeEfectivo = 1 - sumaPct;
      gg.asignado = sinDesignar - repartido;
    }

    for (final e in libro.egresos) {
      if (!_hasta(e.fecha, mes)) continue;
      if (esRemesa(e)) {
        gg?.gastos += impuesto(e);
      } else {
        mapa[deptoDeEgreso(e)]?.gastos += total(e);
      }
    }
    for (final t in libro.trasladosDepto) {
      if (!_hasta(t.fecha, mes)) continue;
      mapa[t.desdeId]?.trasladosNetos -= t.monto;
      mapa[t.haciaId]?.trasladosNetos += t.monto;
    }
    return mapa.values.toList();
  }

  Resumen resumen(int mes) {
    final r = Resumen();
    for (final i in libro.ingresos) {
      if (!_hasta(i.fecha, mes)) continue;
      r.ingresos += i.monto;
      if (i.conceptoId == idDiezmo) r.diezmos += i.monto;
    }
    r.ofrendasYOtros = r.ingresos - r.diezmos;
    for (final e in libro.egresos) {
      if (!_hasta(e.fecha, mes)) continue;
      if (esRemesa(e)) {
        r.remesado += e.monto;
        r.gastosIglesia += impuesto(e);
      } else {
        r.gastosIglesia += total(e);
      }
    }
    r.pendiente = pendiente(mes);
    r.dinero = totalDinero(mes);
    for (final s in departamentos(mes)) {
      r.fondos += s.saldo;
    }
    return r;
  }

  /// De lo que entró en el mes, qué se queda en la iglesia y qué va al campo.
  ({int iglesia, int campo}) repartoDelMes(int mes) {
    var iglesia = 0, total = 0;
    for (final i in libro.ingresos) {
      if (i.fecha.year != libro.anio || i.fecha.month != mes) continue;
      iglesia += reparto(i).local;
      total += i.monto;
    }
    return (iglesia: iglesia, campo: total - iglesia);
  }

  /// Último mes con movimientos; enero si no hay ninguno.
  int get ultimoMes {
    var m = 1;
    void ver(DateTime f) {
      if (f.year == libro.anio && f.month > m) m = f.month;
    }

    for (final i in libro.ingresos) { ver(i.fecha); }
    for (final e in libro.egresos) { ver(e.fecha); }
    for (final t in libro.trasladosCuenta) { ver(t.fecha); }
    for (final t in libro.trasladosDepto) { ver(t.fecha); }
    return m;
  }

  /// Dinero al empezar el mes.
  int dineroAlIniciar(int mes) =>
      mes == 1 ? libro.cuentas.fold(0, (a, c) => a + c.inicial) : totalDinero(mes - 1);

  int ingresosDelMes(int mes) {
    var s = 0;
    for (final i in libro.ingresos) {
      if (_en(i.fecha, mes, mes)) s += i.monto;
    }
    return s;
  }

  /// Egresos del mes (incluye remesas e impuestos).
  int egresosDelMes(int mes) {
    var s = 0;
    for (final e in libro.egresos) {
      if (_en(e.fecha, mes, mes)) s += total(e);
    }
    return s;
  }

  Map<String, int> ingresosPorConcepto(int desde, int hasta) {
    final m = <String, int>{};
    for (final i in libro.ingresos) {
      if (!_en(i.fecha, desde, hasta)) continue;
      m[i.conceptoId] = (m[i.conceptoId] ?? 0) + i.monto;
    }
    return m;
  }

  Map<String, int> egresosPorCategoria(int desde, int hasta) {
    final m = <String, int>{};
    for (final e in libro.egresos) {
      if (!_en(e.fecha, desde, hasta)) continue;
      m[e.categoriaId] = (m[e.categoriaId] ?? 0) + total(e);
    }
    return m;
  }

  Map<String, int> gastosPorDepto(int desde, int hasta) {
    final m = <String, int>{};
    for (final e in libro.egresos) {
      if (!_en(e.fecha, desde, hasta)) continue;
      final monto = esRemesa(e) ? impuesto(e) : total(e);
      if (monto == 0) continue;
      final id = esRemesa(e) ? idGastosGenerales : deptoDeEgreso(e);
      m[id] = (m[id] ?? 0) + monto;
    }
    return m;
  }

  RemesaMes remesa(int mes) {
    final r = RemesaMes();
    for (final i in libro.ingresos) {
      if (!_en(i.fecha, mes, mes)) continue;
      final p = reparto(i);
      if (i.conceptoId == idDiezmo) {
        r.diezmos += p.campo;
      } else {
        r.ofrendasCampo += p.campo;
      }
      r.mundial += p.mundial;
      r.radio += p.radio;
      p.otros.forEach((n, v) => r.otros[n] = (r.otros[n] ?? 0) + v);
    }
    for (final e in libro.egresos) {
      if (esRemesa(e) && _en(e.fecha, mes, mes)) r.remitido += e.monto;
    }
    r.pendienteAcumulado = pendiente(mes);
    return r;
  }

  List<Partida> marcadas(String cuentaId) => _partidas(cuentaId, 12, (b) => b != null);

  /// Partidas del año sin fecha de banco, sin importar el mes.
  List<Partida> sinBanco(String cuentaId) => _partidas(cuentaId, 12, (b) => b == null);

  List<Partida> enTransito(String cuentaId, int mes) {
    final corte = DateTime(libro.anio, mes + 1, 0);
    bool pendienteBanco(DateTime? b) => b == null || b.isAfter(corte);
    return _partidas(cuentaId, mes, pendienteBanco);
  }

  List<Partida> _partidas(String cuentaId, int mes, bool Function(DateTime?) pendienteBanco) {
    final lista = <Partida>[];
    for (final t in libro.transito) {
      if (t.cuentaId == cuentaId && pendienteBanco(t.fechaBanco)) {
        lista.add(Partida(
            id: t.id, fechaBanco: t.fechaBanco,
            fecha: t.fecha, monto: t.monto, descripcion: t.descripcion,
            marcar: (f) => t.fechaBanco = f));
      }
    }
    for (final i in libro.ingresos) {
      if (i.cuentaId == cuentaId && _hasta(i.fecha, mes) && pendienteBanco(i.fechaBanco)) {
        lista.add(Partida(
            id: 'ing-${i.id}',
            fechaBanco: i.fechaBanco,
            fecha: i.fecha,
            monto: i.monto,
            grupo: i.sobreId,
            descripcion: tr('Ingreso {0} {1} {2}', [i.recibo, libro.nombreConcepto(i.conceptoId), i.aportante]),
            marcar: (f) => i.fechaBanco = f));
      }
    }
    for (final e in libro.egresos) {
      if (e.cuentaId == cuentaId && _hasta(e.fecha, mes) && pendienteBanco(e.fechaBanco)) {
        lista.add(Partida(
            id: 'egr-${e.id}',
            fechaBanco: e.fechaBanco,
            fecha: e.fecha,
            monto: -total(e),
            referencia: e.comprobante,
            impuesto: impuesto(e),
            descripcion: tr('Egreso {0} {1}', [e.comprobante, e.beneficiario]),
            marcar: (f) => e.fechaBanco = f));
      }
    }
    for (final t in libro.trasladosCuenta) {
      if (!_hasta(t.fecha, mes) || !pendienteBanco(t.fechaBanco)) continue;
      if (t.haciaId == cuentaId || t.desdeId == cuentaId) {
        final entra = t.haciaId == cuentaId;
        lista.add(Partida(
            id: 'tc-${t.id}-$cuentaId',
            fechaBanco: t.fechaBanco,
            fecha: t.fecha,
            monto: entra ? t.monto : -t.monto,
            referencia: t.referencia,
            descripcion: tr('Traslado {0} {1}', [t.referencia, t.descripcion]),
            marcar: (f) => t.fechaBanco = f));
      }
    }
    lista.sort((a, b) => a.fecha.compareTo(b.fecha));
    return lista;
  }

  Conciliacion conciliacion(String cuentaId, int mes) {
    final c = Conciliacion();
    for (final x in libro.extractos) {
      if (x.cuentaId == cuentaId && x.mes == mes) {
        c.estadoCuenta = x.saldo;
        c.ajuste = x.ajuste;
      }
    }
    c.partidas = enTransito(cuentaId, mes);
    for (final p in c.partidas) {
      if (p.monto >= 0) {
        c.depositos += p.monto;
      } else {
        c.pagos += -p.monto;
      }
    }
    c.libros = saldoCuenta(cuentaId, mes);
    return c;
  }

  /// Crea el libro del año siguiente con los saldos de cierre.
  Libro libroSiguiente() {
    final nuevo = Libro.fromJson(libro.toJson());
    nuevo.anio = libro.anio + 1;
    nuevo.ingresos = [];
    nuevo.egresos = [];
    nuevo.trasladosDepto = [];
    nuevo.trasladosCuenta = [];
    nuevo.extractos = [];
    nuevo.conteos = [];
    nuevo.transito = [];
    trasladarSaldos(nuevo);
    return nuevo;
  }

  /// Copia los saldos de cierre de este año como saldos iniciales de [destino].
  void trasladarSaldos(Libro destino) {
    destino.pendienteAnterior = pendiente(12);
    for (final c in destino.cuentas) {
      if (cuenta(c.id) != null) c.inicial = saldoCuenta(c.id, 12);
    }
    final saldos = {for (final s in departamentos(12)) s.depto.id: s.saldo};
    for (final d in destino.departamentos) {
      final s = saldos[d.id];
      if (s != null) d.inicial = s;
    }
    final yaMarcadas = {for (final t in destino.transito) t.id: t.fechaBanco};
    final arrastre = <Transito>[];
    for (final c in libro.cuentas) {
      if (!c.esBanco) continue;
      for (final p in enTransito(c.id, 12)) {
        arrastre.add(Transito(
            id: p.id,
            fecha: p.fecha,
            cuentaId: c.id,
            monto: p.monto,
            descripcion: p.descripcion,
            fechaBanco: yaMarcadas.containsKey(p.id) ? yaMarcadas[p.id] : p.fechaBanco));
      }
    }
    destino.transito = arrastre;
  }
}
