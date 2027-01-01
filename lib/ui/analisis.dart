// Gráficos del año. El título de cada uno dice la conclusión.
import 'package:flutter/material.dart';

import '../almacen.dart';
import '../contabilidad.dart';
import '../formato.dart';
import '../modelos.dart';
import 'comunes.dart';
import 'iconos.dart';
import 'vista_informe.dart';

/// «150 mil», «1.2 M»: para ejes y etiquetas cortas.
String montoCorto(int centavos) {
  final p = centavos / 100;
  final a = p.abs();
  final signo = p < 0 ? '−' : '';
  String n(double v) => v >= 10 || v == v.roundToDouble() ? v.round().toString() : v.toStringAsFixed(1);
  if (a >= 999500) return '$signo${n(a / 1000000)} M';
  if (a >= 1000) return '$signo${n(a / 1000)} mil';
  return '$signo${a.round()}';
}

/// Paso redondo para que el eje tenga de 3 a 5 líneas.
int pasoDeEje(int mayor) {
  if (mayor <= 0) return 100;
  var base = 1;
  while (base * 10 <= mayor) {
    base *= 10;
  }
  for (final n in [0.2, 0.25, 0.5, 1, 2, 2.5, 5, 10]) {
    final paso = (base * n).round();
    if (paso > 0 && mayor / paso <= 4) return paso;
  }
  return base * 10;
}

enum _Vista { resumen, ingresos, gastos }

class PantallaAnalisis extends StatefulWidget {
  const PantallaAnalisis({super.key});
  @override
  State<PantallaAnalisis> createState() => _PantallaAnalisisState();
}

class _PantallaAnalisisState extends State<PantallaAnalisis> {
  _Vista _vista = _Vista.resumen;
  int? _mes;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: almacen,
    builder: (context, _) {
      final d = almacen.datos;
      final l = d.libro;
      final calc = Calculo(l);
      final hasta = calc.ultimoMes;
      final mes = (_mes ?? almacen.mes).clamp(1, hasta);
      final vacio = l.ingresos.isEmpty && l.egresos.isEmpty;
      return Scaffold(
        appBar: AppBar(
          title: const Text('Análisis'),
          actions: [
            if (d.libros.length > 1)
              PopupMenuButton<int>(
                tooltip: 'Cambiar de año',
                onSelected: (a) => guardarCambio(context, () => d.activo = a),
                itemBuilder: (_) => [
                  for (final a in d.libros.keys.toList()..sort())
                    PopupMenuItem(value: a, child: Text('Año $a')),
                ],
                child: Pastilla('Año ${d.activo}'),
              )
            else
              Text('Año ${d.activo}', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(width: 16),
          ],
        ),
        body: Column(
          children: [
            Segmentos(
              const {
                _Vista.resumen: 'Resumen',
                _Vista.ingresos: 'Ingresos',
                _Vista.gastos: 'Gastos',
              },
              _vista,
              (v) => setState(() => _vista = v),
            ),
            Expanded(
              child: ListView(
                key: ValueKey(_vista),
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                children: vacio
                    ? const [
                        Padding(
                          padding: EdgeInsets.all(4),
                          child: Text(
                            'Cuando registre sobres y gastos, aquí verá cómo se mueve el dinero de la iglesia.',
                          ),
                        ),
                      ]
                    : switch (_vista) {
                        _Vista.resumen => _resumen(calc, hasta, mes),
                        _Vista.ingresos => _ingresos(l, calc, hasta),
                        _Vista.gastos => _gastos(l, calc, hasta),
                      },
              ),
            ),
          ],
        ),
      );
    },
  );

  List<Widget> _resumen(Calculo calc, int hasta, int mes) {
    final m = Marca.de(context);
    final reparto = [for (var i = 1; i <= hasta; i++) calc.repartoDelMes(i)];
    final gasto = [
      for (var i = 1; i <= hasta; i++) calc.gastosPorDepto(i, i).values.fold(0, (a, b) => a + b),
    ];
    final iglesia = reparto.fold(0, (a, r) => a + r.iglesia);
    final total = reparto.fold(0, (a, r) => a + r.iglesia + r.campo);
    final r = reparto[mes - 1];
    final sobra = r.iglesia - gasto[mes - 1];
    final nombre = meses[mes - 1];
    final dinero = [for (var i = 0; i <= hasta; i++) i == 0 ? calc.dineroAlIniciar(1) : calc.totalDinero(i)];
    final cambio = dinero.last - dinero.first;
    void elegir(int i) => setState(() => _mes = i);
    return [
      if (total > 0)
        _Tarjeta(
          'De cada RD\$ 100 que entran, ${(iglesia * 100 / total).round()} se quedan en la iglesia',
          'Toque un mes para ver sus cifras',
          [
            _Clave(m.iglesia, 'De la iglesia', r.iglesia),
            _Clave(m.campo, 'Para el campo', r.campo),
            _Columnas(
              [for (final x in reparto) [x.iglesia, x.campo]],
              [m.iglesia, m.campo],
              nombres: const ['de la iglesia', 'para el campo'],
              apiladas: true,
              elegido: mes,
              alElegir: elegir,
            ),
          ],
        ),
      _Tarjeta(
        sobra < 0
            ? 'En ${nombre.toLowerCase()} se gastó más de lo que quedó'
            : 'En ${nombre.toLowerCase()} se gastó menos de lo que quedó',
        sobra < 0
            ? 'La diferencia, ${rd(-sobra)}, salió de los fondos'
            : 'La diferencia, ${rd(sobra)}, pasó a los fondos',
        [
          _Clave(m.iglesia, 'Quedó en la iglesia', r.iglesia),
          _Clave(m.gasto, 'Se gastó', gasto[mes - 1]),
          _Columnas(
            [for (var i = 0; i < hasta; i++) [reparto[i].iglesia, gasto[i]]],
            [m.iglesia, m.gasto],
            nombres: const ['quedó en la iglesia', 'se gastó'],
            elegido: mes,
            alElegir: elegir,
          ),
        ],
      ),
      _Tarjeta(
        cambio == 0
            ? 'Hay el mismo dinero que al empezar el año'
            : 'El dinero ${cambio > 0 ? 'subió' : 'bajó'} ${rd(cambio.abs())} desde enero',
        'Caja y bancos al cierre de cada mes',
        [_Linea(dinero)],
      ),
      Grupo([
        Renglon(
          'Ver las cifras en tabla',
          icono: Iconos.informes,
          nota: 'Resumen anual',
          alTocar: () => abrir(context, VistaInforme.anual()),
        ),
      ]),
    ];
  }

  String _rango(int hasta) =>
      hasta == 1 ? 'en enero' : 'de enero a ${meses[hasta - 1].toLowerCase()}';

  List<Widget> _ingresos(Libro l, Calculo calc, int hasta) {
    final conceptos = _ordenados(calc.ingresosPorConcepto(1, 12), l.nombreConcepto);
    final total = conceptos.fold(0, (a, c) => a + c.$2);
    final azul = Theme.of(context).colorScheme.primary;
    final mes = almacen.mes;
    final dias = <DateTime, int>{};
    for (final i in l.ingresos) {
      if (i.fecha.year == l.anio && i.fecha.month == mes && i.fecha.weekday == DateTime.saturday) {
        dias.update(i.fecha, (v) => v + i.monto, ifAbsent: () => i.monto);
      }
    }
    final sabados = dias.keys.toList()..sort();
    return [
      if (total == 0)
        const Padding(padding: EdgeInsets.all(4), child: Text('Este año no tiene ingresos.'))
      else
        _Tarjeta(
          '${conceptos.first.$1} es el ${(conceptos.first.$2 * 100 / total).round()}% de lo que entra',
          '${rd(total)} ${_rango(hasta)}',
          [_Filas(_resumir(conceptos, 'conceptos'), azul)],
        ),
      if (sabados.isNotEmpty)
        _Tarjeta(
          sabados.length == 1
              ? 'El sábado ${sabados.first.day} entraron ${rd(dias[sabados.first]!)}'
              : dias.values.toSet().length == 1
              ? 'Entró lo mismo cada sábado'
              : 'El sábado ${sabados.reduce((a, b) => dias[a]! >= dias[b]! ? a : b).day} fue el de mayor entrada',
          'Sábados de ${meses[mes - 1].toLowerCase()}, ${rd(dias.values.fold(0, (a, b) => a + b))} en total',
          [
            _Columnas(
              [for (final f in sabados) [dias[f]!]],
              [azul],
              nombres: const ['entraron'],
              etiquetas: [for (final f in sabados) '${f.day} ${mesCorto(f.month)}.'],
              conValor: true,
            ),
          ],
        ),
    ];
  }

  List<Widget> _gastos(Libro l, Calculo calc, int hasta) {
    final m = Marca.de(context);
    final deptos = _ordenados(calc.gastosPorDepto(1, 12), l.nombreDepto);
    final categorias = _ordenados(
      {
        for (final e in calc.egresosPorCategoria(1, 12).entries)
          if (e.key != idRemesa) e.key: e.value,
      },
      l.nombreCategoria,
    );
    final total = deptos.fold(0, (a, c) => a + c.$2);
    if (total == 0) {
      return const [Padding(padding: EdgeInsets.all(4), child: Text('Este año no tiene gastos.'))];
    }
    return [
      _Tarjeta(
        '${deptos.first.$1} usa el ${(deptos.first.$2 * 100 / total).round()}% del gasto',
        'Gasto por departamento, ${rd(total)} ${_rango(hasta)}',
        [_Filas(_resumir(deptos, 'departamentos'), m.gasto)],
      ),
      if (categorias.isNotEmpty)
        _Tarjeta(
          'El mayor gasto es ${categorias.first.$1.toLowerCase()}',
          'Gasto por categoría, sin la remesa',
          [_Filas(_resumir(categorias, 'categorías'), m.gasto)],
        ),
    ];
  }

  List<(String, int)> _ordenados(Map<String, int> m, String Function(String) nombre) => [
    for (final e in m.entries.toList()..sort((a, b) => b.value.compareTo(a.value)))
      if (e.value > 0) (nombre(e.key), e.value),
  ];

  /// Los siete mayores y el resto en una sola fila gris.
  List<(String, int, bool)> _resumir(List<(String, int)> lista, String plural) {
    final caben = lista.length <= 8 ? lista.length : 7;
    return [
      for (final (n, v) in lista.take(caben)) (n, v, false),
      if (caben < lista.length)
        (
          'Otros ${lista.length - caben} $plural',
          lista.skip(caben).fold(0, (a, x) => a + x.$2),
          true,
        ),
    ];
  }
}

class _Tarjeta extends StatelessWidget {
  const _Tarjeta(this.titulo, this.nota, this.hijos);
  final String titulo;
  final String nota;
  final List<Widget> hijos;
  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 14),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              titulo,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 18),
            ),
          ),
          const SizedBox(height: 2),
          Text(nota, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 10),
          ...hijos,
        ],
      ),
    ),
  );
}

class _Clave extends StatelessWidget {
  const _Clave(this.color, this.nombre, this.monto);
  final Color color;
  final String nombre;
  final int monto;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Row(
      children: [
        Container(
          width: 11,
          height: 11,
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
        ),
        const SizedBox(width: 8),
        Flexible(child: Text(nombre, style: Theme.of(context).textTheme.bodyMedium)),
        const SizedBox(width: 8),
        Cifra(monto, tamano: 15),
      ],
    ),
  );
}

/// Barras horizontales con nombre y monto.
class _Filas extends StatelessWidget {
  const _Filas(this.filas, this.color);
  final List<(String, int, bool)> filas;
  final Color color;
  @override
  Widget build(BuildContext context) {
    final mayor = filas.fold(1, (a, f) => f.$2 > a ? f.$2 : a);
    return Column(
      children: [
        for (final (nombre, monto, resto) in filas)
          MergeSemantics(
            child: Padding(
              padding: const EdgeInsets.only(top: 6, bottom: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(nombre, style: Theme.of(context).textTheme.bodyMedium)),
                      const SizedBox(width: 12),
                      Cifra(monto, tamano: 15),
                    ],
                  ),
                  const SizedBox(height: 4),
                  FractionallySizedBox(
                    widthFactor: (monto / mayor).clamp(0.01, 1.0).toDouble(),
                    child: Container(
                      height: 12,
                      decoration: BoxDecoration(
                        color: resto ? const Color(0xFF7C8A97) : color,
                        borderRadius: const BorderRadius.horizontal(right: Radius.circular(4)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Columnas por mes, apiladas o lado a lado. Cada mes se toca en todo su alto.
class _Columnas extends StatelessWidget {
  const _Columnas(
    this.valores,
    this.colores, {
    required this.nombres,
    this.etiquetas,
    this.apiladas = false,
    this.conValor = false,
    this.elegido,
    this.alElegir,
  });
  final List<List<int>> valores;
  final List<Color> colores;
  final List<String> nombres;
  final List<String>? etiquetas;
  final bool apiladas;
  final bool conValor;
  final int? elegido;
  final ValueChanged<int>? alElegir;

  static const _alto = 180.0;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final m = Marca.de(context);
    final fondo = tema.cardTheme.color ?? tema.colorScheme.surface;
    int alturaDe(List<int> v) =>
        apiladas ? v.fold(0, (a, b) => a + b) : v.reduce((a, b) => a > b ? a : b);
    final mayor = valores.map(alturaDe).fold(1, (a, b) => a > b ? a : b);
    final paso = pasoDeEje(mayor);
    final lineas = conValor ? 0 : (mayor / paso).ceil();
    final tope = conValor ? mayor : paso * lineas;
    final muchos = valores.length > 4;
    double px(int v) => v <= 0 ? 0 : (v / tope * _alto).clamp(1.5, _alto).toDouble();

    Widget barra(int v, Color color, double ancho, {required bool punta}) => Container(
      width: ancho,
      height: px(v),
      decoration: BoxDecoration(
        color: color,
        borderRadius: punta ? const BorderRadius.vertical(top: Radius.circular(4)) : null,
      ),
    );

    Widget columna(int i) {
      final v = valores[i];
      final texto = etiquetas?[i] ?? (muchos ? mesCorto(i + 1) : meses[i]);
      final activa = elegido == i + 1;
      return Expanded(
        child: Semantics(
          button: alElegir != null,
          selected: activa,
          label:
              '${etiquetas?[i] ?? meses[i]}: ${[for (var s = 0; s < v.length; s++) '${nombres[s]} ${rd(v[s])}'].join(', ')}',
          excludeSemantics: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: alElegir == null ? null : () => alElegir!(i + 1),
            child: LayoutBuilder(
              builder: (context, caja) {
                final ancho = (caja.maxWidth * 0.3).clamp(5.0, 24.0).toDouble();
                return Column(
                  children: [
                    SizedBox(
                      height: _alto + (conValor ? 26 : 8),
                      child: apiladas
                          ? Column(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                for (var s = v.length - 1; s >= 0; s--) ...[
                                  barra(
                                    v[s],
                                    colores[s],
                                    ancho,
                                    punta: !v.skip(s + 1).any((x) => x > 0),
                                  ),
                                  if (s > 0 && v[s] > 0 && v[s - 1] > 0)
                                    Container(width: ancho, height: 2, color: fondo),
                                ],
                              ],
                            )
                          : Column(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                if (conValor)
                                  FittedBox(
                                    child: Cifra(v.first, tamano: 13.5),
                                  ),
                                if (conValor) const SizedBox(height: 4),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    for (var s = 0; s < v.length; s++) ...[
                                      if (s > 0) const SizedBox(width: 2),
                                      barra(v[s], colores[s], ancho, punta: true),
                                    ],
                                  ],
                                ),
                              ],
                            ),
                    ),
                    Container(height: 1, color: m.borde),
                    Container(
                      margin: const EdgeInsets.only(top: 6),
                      constraints: const BoxConstraints(minHeight: 32),
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      decoration: BoxDecoration(
                        color: activa ? tema.colorScheme.primary : null,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          texto,
                          style: tema.textTheme.labelMedium?.copyWith(
                            color: activa ? tema.colorScheme.onPrimary : null,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (var n = 1; n <= lineas; n++)
            Positioned(
              left: 0,
              right: 0,
              top: 8 + _alto - _alto * n / lineas - 15,
              child: ExcludeSemantics(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      montoCorto(paso * n),
                      textScaler: TextScaler.noScaling,
                      style: tema.textTheme.labelSmall?.copyWith(height: 15 / 11, fontSize: 11),
                    ),
                    Container(height: 1, color: m.linea),
                  ],
                ),
              ),
            ),
          Padding(
            padding: EdgeInsets.only(left: conValor ? 0 : 44),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [for (var i = 0; i < valores.length; i++) columna(i)],
            ),
          ),
        ],
      ),
    );
  }
}

/// Dinero al inicio y al cierre de cada mes.
class _Linea extends StatelessWidget {
  const _Linea(this.valores);
  final List<int> valores;
  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final muchos = valores.length > 5;
    String nombre(int i) => i == 0
        ? 'Inicio'
        : muchos
        ? mesCorto(i)
        : meses[i - 1];
    return Semantics(
      label: [for (final (i, v) in valores.indexed) '${nombre(i)}: ${rd(v)}'].join(', '),
      excludeSemantics: true,
      child: Column(
        children: [
          SizedBox(
            height: 170,
            width: double.infinity,
            child: CustomPaint(
              painter: _PintorLinea(
                valores,
                color: tema.colorScheme.primary,
                fondo: tema.cardTheme.color ?? tema.colorScheme.surface,
                eje: Marca.de(context).borde,
                estilo: TextStyle(
                  fontFamily: Marca.de(context).cifras,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: tema.colorScheme.onSurface,
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              for (var i = 0; i < valores.length; i++)
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(nombre(i), style: tema.textTheme.labelMedium),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PintorLinea extends CustomPainter {
  _PintorLinea(
    this.valores, {
    required this.color,
    required this.fondo,
    required this.eje,
    required this.estilo,
  });
  final List<int> valores;
  final Color color;
  final Color fondo;
  final Color eje;
  final TextStyle estilo;

  @override
  void paint(Canvas canvas, Size s) {
    final mayor = valores.fold(0, (a, b) => a > b ? a : b);
    final menor = valores.fold(0, (a, b) => a < b ? a : b);
    final rango = (mayor - menor) == 0 ? 1 : mayor - menor;
    const arriba = 30.0;
    final alto = s.height - arriba - (menor < 0 ? 12 : 1);
    double y(int v) => arriba + alto * (1 - (v - menor) / rango);
    final ancho = s.width / valores.length;
    final puntos = [
      for (final (i, v) in valores.indexed) Offset(ancho * (i + 0.5), y(v)),
    ];
    canvas.drawLine(Offset(0, y(0)), Offset(s.width, y(0)), Paint()..color = eje);
    if (puntos.length > 1) {
      canvas
        ..drawPath(
          Path()..addPolygon(
            [Offset(puntos.first.dx, y(0)), ...puntos, Offset(puntos.last.dx, y(0))],
            true,
          ),
          Paint()..color = color.withValues(alpha: 0.08),
        )
        ..drawPath(
          Path()..addPolygon(puntos, false),
          Paint()
            ..color = color
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..strokeJoin = StrokeJoin.round,
        );
    }
    // Con muchos meses solo se rotulan el primero, el último, el mayor y el menor.
    final rotular = valores.length <= 5
        ? {for (var i = 0; i < valores.length; i++) i}
        : {
            0,
            valores.length - 1,
            valores.indexOf(valores.reduce((a, b) => a > b ? a : b)),
            valores.indexOf(valores.reduce((a, b) => a < b ? a : b)),
          };
    for (final (i, p) in puntos.indexed) {
      canvas
        ..drawCircle(p, 6, Paint()..color = fondo)
        ..drawCircle(p, 4, Paint()..color = color);
      if (!rotular.contains(i)) continue;
      final t = TextPainter(
        text: TextSpan(text: montoCorto(valores[i]), style: estilo),
        textDirection: TextDirection.ltr,
      )..layout();
      final x = (p.dx - t.width / 2).clamp(0.0, s.width - t.width).toDouble();
      t.paint(canvas, Offset(x, p.dy - 26));
      t.dispose();
    }
  }

  @override
  bool shouldRepaint(_PintorLinea o) =>
      o.valores.toString() != valores.toString() || o.color != color || o.fondo != fondo;
}
