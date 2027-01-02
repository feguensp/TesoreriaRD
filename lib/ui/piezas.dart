// Piezas visuales compartidas: títulos, grupos de filas, montos y la barra de dos colores.
import 'dart:math';

import 'package:flutter/material.dart';

import '../almacen.dart';
import '../animaciones.dart';
import '../formato.dart';
import '../idioma.dart';
import '../modelos.dart';
import '../permisos.dart';
import '../tema.dart';
import 'adaptable.dart';
import 'iconos.dart';

/// Texto sobre el azul de las cabeceras, igual en los dos temas.
const suaveEnAzul = Color(0xFFC6D1DC);
const _bordeEnAzul = Color(0xFF54687F);

/// Título de una sección, con una acción opcional a la derecha.
class Titulo extends StatelessWidget {
  const Titulo(this.texto, {super.key, this.accion, this.alTocar});
  final String texto;
  final String? accion;
  final VoidCallback? alTocar;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
    child: Row(
      children: [
        // En dos columnas, un título con acción queda a la altura del que no la tiene.
        if (dosColumnas(context)) const SizedBox(height: 40),
        Expanded(
          child: Semantics(
            header: true,
            child: Text(texto, style: Theme.of(context).textTheme.titleMedium),
          ),
        ),
        if (accion != null) Enlace(accion!, alTocar),
      ],
    ),
  );
}

/// Acción secundaria en texto subrayado.
class Enlace extends StatelessWidget {
  const Enlace(this.texto, this.alTocar, {super.key});
  final String texto;
  final VoidCallback? alTocar;

  @override
  Widget build(BuildContext context) => TextButton(
    style: TextButton.styleFrom(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      visualDensity: VisualDensity.compact,
      textStyle: Theme.of(
        context,
      ).textTheme.labelLarge?.copyWith(decoration: TextDecoration.underline),
    ),
    onPressed: alTocar,
    child: Text(texto),
  );
}

/// Tarjeta con filas separadas por una línea.
class Grupo extends StatelessWidget {
  const Grupo(this.filas, {super.key});
  final List<Widget> filas;

  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    margin: const EdgeInsets.only(bottom: 8),
    child: Acomodar(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, f) in filas.indexed) ...[if (i > 0) const Divider(height: 1), f],
        ],
      ),
    ),
  );
}

class Renglon extends StatelessWidget {
  const Renglon(
    this.titulo, {
    super.key,
    this.icono,
    this.inicial,
    this.nota,
    this.monto,
    this.cola,
    this.color,
    this.colorNota,
    this.colorTitulo,
    this.fuerte = false,
    this.alTocar,
  });
  final String titulo;
  final Dibujo? icono;
  final Widget? inicial;
  final String? nota;
  final int? monto;
  final Widget? cola;
  final Color? color;
  final Color? colorNota;
  final Color? colorTitulo;
  final bool fuerte;
  final VoidCallback? alTocar;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final suave = Marca.de(context).suave;
    return InkWell(
      onTap: alTocar,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: nota == null ? 54 : 64),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              if (inicial != null) ...[
                inicial!,
                const SizedBox(width: 14),
              ] else if (icono != null) ...[
                Icono(icono!, tamano: 22, color: color ?? suave),
                const SizedBox(width: 14),
              ],
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      titulo,
                      style: textos.bodyLarge?.copyWith(
                        fontWeight: fuerte ? FontWeight.w600 : null,
                        color: colorTitulo,
                      ),
                    ),
                    if (nota != null && nota!.isNotEmpty)
                      Text(nota!, style: textos.bodySmall?.copyWith(color: colorNota)),
                  ],
                ),
              ),
              for (final c in [if (monto != null) Cifra(monto!), ?cola]) ...[
                const SizedBox(width: 12),
                // Con letra muy grande, el monto se ajusta antes de empujar al nombre.
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: min(240, MediaQuery.sizeOf(context).width * 0.4),
                  ),
                  child: FittedBox(fit: BoxFit.scaleDown, child: c),
                ),
              ],
              if (alTocar != null && monto == null && cola == null) ...[
                const SizedBox(width: 12),
                Icono(Iconos.siguiente, tamano: 18, color: suave),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Monto sin «RD$»: toda la app está en pesos. Los negativos van en rojo si se pide.
class Cifra extends StatelessWidget {
  const Cifra(this.centavos, {super.key, this.tamano = 16, this.color, this.alerta = false, this.moneda = false});
  final int centavos;
  final double tamano;
  final Color? color;
  final bool alerta;
  final bool moneda;

  @override
  Widget build(BuildContext context) => Text(
    moneda ? 'RD\$ ${cifra(centavos)}' : cifra(centavos),
    maxLines: 1,
    softWrap: false,
    style: TextStyle(
      fontFamily: Marca.de(context).cifras,
      fontSize: tamano,
      height: 1.2,
      fontWeight: FontWeight.w600,
      fontFeatures: const [FontFeature.tabularFigures()],
      color: color ?? (alerta && centavos < 0 ? Theme.of(context).colorScheme.error : null),
    ),
  );
}

/// Dos letras en un cuadro, para reconocer a una persona.
class Iniciales extends StatelessWidget {
  const Iniciales(this.nombre, {super.key});
  final String nombre;

  @override
  Widget build(BuildContext context) {
    final partes = nombre.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    final letras = partes.isEmpty
        ? '?'
        : [partes.first, if (partes.length > 1) partes[1]]
              .map((p) => String.fromCharCode(p.runes.first))
              .join()
              .toUpperCase();
    return ExcludeSemantics(
      child: Container(
        width: 40,
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Marca.de(context).linea,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          letras,
          textScaler: TextScaler.noScaling,
          style: Theme.of(context).textTheme.titleSmall?.copyWith(fontSize: 13.5),
        ),
      ),
    );
  }
}

/// Jade, de la iglesia; oro, del campo. El corte va a 45° y [parte] es lo de la iglesia (0 a 1).
class BarraDosColores extends StatelessWidget {
  const BarraDosColores(this.parte, {super.key, this.alto = altoNormal, this.radio = 0});
  static const altoNormal = 44.0;

  /// Bajo el balance: más baja, con margen y esquinas redondeadas.
  static const altoBalance = 32.0;
  static const radioBalance = 8.0;
  final double parte;
  final double alto;
  final double radio;

  @override
  Widget build(BuildContext context) {
    final m = Marca.de(context);
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radio),
        child: Deslizar(
          parte.clamp(0.0, 1.0).toDouble(),
          (p) => CustomPaint(
            size: Size(double.infinity, alto),
            painter: _PintorBarra(p, m.jade, m.oro),
          ),
        ),
      ),
    );
  }
}

class _PintorBarra extends CustomPainter {
  _PintorBarra(this.parte, this.jade, this.oro);
  final double parte;
  final Color jade;
  final Color oro;

  @override
  void paint(Canvas canvas, Size s) {
    final pintura = Paint()..isAntiAlias = true;
    if (parte <= 0 || parte >= 1) {
      canvas.drawRect(Offset.zero & s, pintura..color = parte <= 0 ? oro : jade);
      return;
    }
    // El centro del corte marca la proporción, sin salirse de los bordes.
    final medio = s.height / 2;
    final hueco = s.height < 20 ? 1.0 : 3.0;
    final x = (s.width * parte).clamp(medio + hueco, s.width - medio - hueco).toDouble();
    final radio = min(6.0, s.height * 0.14);
    canvas
      ..drawPath(
        _lado(
          Offset.zero,
          Offset(x + medio - hueco, 0),
          Offset(x - medio - hueco, s.height),
          Offset(0, s.height),
          radio,
        ),
        pintura..color = jade,
      )
      ..drawPath(
        _lado(
          Offset(s.width, s.height),
          Offset(x - medio + hueco, s.height),
          Offset(x + medio + hueco, 0),
          Offset(s.width, 0),
          radio,
        ),
        pintura..color = oro,
      );
  }

  /// Cuadrilátero con [b] y [c], las esquinas del corte, redondeadas. [a] y [d] quedan rectas.
  static Path _lado(Offset a, Offset b, Offset c, Offset d, double radio) {
    final camino = Path()..moveTo(a.dx, a.dy);
    void esquina(Offset antes, Offset v, Offset despues) {
      final u = antes - v, w = despues - v;
      final corto = min(u.distance, w.distance);
      if (corto < 0.01) return camino.lineTo(v.dx, v.dy);
      final coseno = (u.dx * w.dx + u.dy * w.dy) / (u.distance * w.distance);
      final tangente = tan(acos(coseno.clamp(-1.0, 1.0)) / 2);
      // Si un lado es muy corto, el redondeo se reduce para caber en él.
      final tramo = min(radio / tangente, corto / 2);
      final inicio = v + u * (tramo / u.distance), fin = v + w * (tramo / w.distance);
      camino
        ..lineTo(inicio.dx, inicio.dy)
        ..arcToPoint(fin, radius: Radius.circular(tramo * tangente));
    }

    esquina(a, b, c);
    esquina(b, c, d);
    return camino
      ..lineTo(d.dx, d.dy)
      ..close();
  }

  @override
  bool shouldRepaint(_PintorBarra o) => o.parte != parte || o.jade != jade || o.oro != oro;
}

/// La T de la app: su travesaño es la barra de dos colores.
class MarcaApp extends StatelessWidget {
  const MarcaApp({super.key, this.tamano = 28});
  final double tamano;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(size: Size.square(tamano), painter: _PintorMarca(Marca.de(context))),
  );
}

class _PintorMarca extends CustomPainter {
  _PintorMarca(this.m);
  final Marca m;
  @override
  void paint(Canvas canvas, Size s) {
    canvas.scale(s.width / 28);
    void figura(List<Offset> p, Color c) =>
        canvas.drawPath(Path()..addPolygon(p, true), Paint()..color = c);
    figura(const [Offset(1, 2), Offset(18, 2), Offset(10, 10), Offset(1, 10)], m.jade);
    figura(const [Offset(20, 2), Offset(27, 2), Offset(27, 10), Offset(12, 10)], m.oro);
    figura(const [
      Offset(10, 12),
      Offset(18, 12),
      Offset(18, 20),
      Offset(10, 26),
    ], const Color(0xFFFFFFFF));
  }

  @override
  bool shouldRepaint(_PintorMarca o) => false;
}

/// Imagen de la iglesia local. Sin imagen no ocupa lugar.
class LogoIglesia extends StatelessWidget {
  const LogoIglesia({super.key, this.tamano = 64, this.derecha = 14});
  final double tamano;
  final double derecha;
  @override
  Widget build(BuildContext context) {
    final bytes = almacen.logo;
    if (bytes == null) return const SizedBox.shrink();
    return Padding(
      padding: EdgeInsets.only(right: derecha),
      child: ClipOval(
        child: Image.memory(
          bytes,
          width: tamano,
          height: tamano,
          fit: BoxFit.cover,
          gaplessPlayback: true,
          semanticLabel: tr('Logo de la iglesia'),
          errorBuilder: (_, _, _) => const SizedBox.shrink(),
        ),
      ),
    );
  }
}

/// Botón con forma de pastilla para el mes o el año.
class Pastilla extends StatelessWidget {
  const Pastilla(this.texto, {super.key, this.enAzul = false});
  final String texto;
  final bool enAzul;
  @override
  Widget build(BuildContext context) {
    final color = enAzul ? Colors.white : Theme.of(context).colorScheme.onSurface;
    return Container(
      constraints: const BoxConstraints(minHeight: 44),
      padding: const EdgeInsets.only(left: 14, right: 8),
      decoration: BoxDecoration(
        border: Border.all(color: enAzul ? _bordeEnAzul : Marca.de(context).borde),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(texto, style: Theme.of(context).textTheme.titleSmall?.copyWith(color: color)),
          const SizedBox(width: 4),
          Icono(Iconos.abajo, tamano: 18, color: color),
        ],
      ),
    );
  }
}

class SelectorMes extends StatelessWidget {
  const SelectorMes({super.key, this.enAzul = false});
  final bool enAzul;
  @override
  Widget build(BuildContext context) => PopupMenuButton<int>(
    tooltip: tr('Cambiar de mes'),
    initialValue: almacen.mes,
    onSelected: almacen.cambiarMes,
    itemBuilder: (_) => [
      for (var m = 1; m <= 12; m++)
        PopupMenuItem(value: m, child: Text(periodo(m, almacen.datos.activo))),
    ],
    child: Pastilla(periodo(almacen.mes, almacen.datos.activo), enAzul: enAzul),
  );
}

/// Título grande de las cuatro páginas principales.
class CabeceraPagina extends StatelessWidget {
  const CabeceraPagina(this.titulo, {super.key, this.derecha});
  final String titulo;
  final Widget? derecha;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 16, 16, 12),
    child: Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(titulo, style: Theme.of(context).textTheme.headlineMedium),
          ),
        ),
        ?derecha,
      ],
    ),
  );
}

/// Vistas de una misma pantalla.
class Segmentos<T> extends StatelessWidget {
  const Segmentos(this.opciones, this.valor, this.alCambiar, {super.key});
  final Map<T, String> opciones;
  final T valor;
  final ValueChanged<T> alCambiar;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final m = Marca.de(context);
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: m.linea, borderRadius: BorderRadius.circular(12)),
      child: Row(
        children: [
          for (final o in opciones.entries)
            Expanded(
              // La más larga recibe un poco más de ancho.
              flex: 10 + o.value.length,
              child: Semantics(
                button: true,
                selected: o.key == valor,
                child: Caja(
                  color: o.key == valor ? tema.cardTheme.color! : m.linea,
                  radio: 10,
                  child: Material(
                    type: MaterialType.transparency,
                    child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => alCambiar(o.key),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 44),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Center(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              o.value,
                              style: tema.textTheme.titleSmall?.copyWith(
                                color: o.key == valor ? null : m.suave,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Barra fija de abajo con el total y el botón de guardar. Va en el cuerpo: así el teclado no la tapa.
class PieAccion extends StatelessWidget {
  const PieAccion({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: Theme.of(context).cardTheme.color,
      border: Border(top: BorderSide(color: Marca.de(context).linea)),
    ),
    child: SafeArea(
      top: false,
      child: Padding(padding: margen(context, arriba: 12, abajo: 14), child: child),
    ),
  );
}

/// Formulario con su barra fija.
class CuerpoFormulario extends StatelessWidget {
  const CuerpoFormulario({
    super.key,
    required this.campos,
    this.pie,
    this.pagina = false,
    this.permiso,
  });

  /// Sin este permiso, los datos se ven pero no se cambian.
  final Permiso? permiso;

  /// Usa todo el ancho de una página en dos columnas.
  final bool pagina;
  final List<Widget> campos;
  final Widget? pie;
  @override
  Widget build(BuildContext context) {
    final necesario = permiso;
    final soloVer = necesario != null && !almacen.puede(necesario);
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: margen(context, abajo: 20, pagina: pagina),
            children: soloVer
                ? [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 0, 4, 14),
                      child: Text(tr('Solo consulta: su perfil no puede cambiar estos datos.')),
                    ),
                    for (final c in campos) IgnorePointer(child: ExcludeFocus(child: c)),
                  ]
                : campos,
          ),
        ),
        if (pie != null && !soloVer) PieAccion(child: pie!),
      ],
    );
  }
}

/// Etiqueta con un monto debajo, para los pies de los formularios.
class TotalPie extends StatelessWidget {
  const TotalPie(this.etiqueta, this.centavos, {super.key});
  final String etiqueta;
  final int centavos;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(etiqueta, style: Theme.of(context).textTheme.bodySmall),
      FittedBox(fit: BoxFit.scaleDown, child: Cifra(centavos, tamano: 27)),
    ],
  );
}

/// Dos campos en la misma fila.
class Pareja extends StatelessWidget {
  const Pareja(this.uno, this.dos, {super.key, this.flexUno = 1, this.flexDos = 1});
  final Widget uno;
  final Widget dos;
  final int flexUno;
  final int flexDos;
  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(flex: flexUno, child: uno),
      const SizedBox(width: 12),
      Expanded(flex: flexDos, child: dos),
    ],
  );
}

/// Nombre de la cuenta con su icono: billetera para efectivo, banco para el resto.
Dibujo iconoCuenta(Cuenta c) => c.esBanco ? Iconos.banco : Iconos.cuentas;
