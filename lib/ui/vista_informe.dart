// Vista previa de un informe: firmas, membrete y cifras principales antes de entregar el PDF.
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../almacen.dart';
import '../contabilidad.dart';
import '../formato.dart';
import '../gestion.dart';
import '../idioma.dart';
import '../permisos.dart';
import '../modelos.dart';
import '../pdf.dart';
import 'adaptable.dart';
import 'comunes.dart';
import 'conteo.dart';
import 'iconos.dart';
import 'iglesia.dart';

/// Nombre, monto y si va resaltado.
typedef CifraInforme = (String, int, bool);

class VistaInforme extends StatefulWidget {
  const VistaInforme({
    super.key,
    required this.titulo,
    required this.encabezado,
    required this.archivo,
    required this.cifras,
    required this.generar,
    this.conFirmas = true,
    this.firmas = const Firmas(),
  });
  final String titulo;
  final String encabezado;
  final String archivo;
  final List<CifraInforme> cifras;
  final Future<Uint8List> Function(Firmas firmas, Uint8List? logo) generar;
  final bool conFirmas;
  final Firmas firmas;

  static VistaInforme mensual(int mes) {
    final d = almacen.datos;
    final calc = Calculo(d.libro);
    final r = calc.resumen(mes);
    return VistaInforme(
      titulo: tr('Informe mensual'),
      encabezado: tr('Informe mensual de tesorería, {0}', [_mes(mes)]),
      archivo: 'Informe_${_sufijo(mes)}.pdf',
      cifras: [
        (tr('Dinero al iniciar'), calc.dineroAlIniciar(mes), false),
        (tr('Ingresos'), calc.ingresosDelMes(mes), false),
        (tr('Egresos'), -calc.egresosDelMes(mes), false),
        (tr('Dinero al cerrar'), r.dinero, true),
        (tr('Fondos de la iglesia'), r.fondos, false),
        (tr('Por remitir al campo'), r.pendiente, false),
      ],
      generar: (f, logo) => pdfInformeMensual(d, mes, firmas: f, logo: logo),
    );
  }

  static VistaInforme remesa(int mes) {
    final d = almacen.datos;
    final r = Calculo(d.libro).remesa(mes);
    return VistaInforme(
      titulo: tr('Remesa al campo'),
      encabezado: tr('Remesa al campo, {0}', [_mes(mes)]),
      archivo: 'Remesa_${_sufijo(mes)}.pdf',
      cifras: [
        (tr('Pendiente de antes'), r.pendienteAcumulado - r.total + r.remitido, false),
        (tr('Diezmos del mes'), r.diezmos, false),
        (tr('Ofrendas para el campo'), r.ofrendasCampo, false),
        (tr('Misión Mundial'), r.mundial, false),
        (tr('Radio Amanecer'), r.radio, false),
        for (final e in r.otros.entries) (e.key, e.value, false),
        (tr('Enviado en el mes'), -r.remitido, false),
        (tr('Total por enviar'), r.pendienteAcumulado, true),
      ],
      generar: (f, logo) => pdfRemesa(d, mes, firmas: f, logo: logo),
    );
  }

  static VistaInforme movimientos(int mes) {
    final d = almacen.datos;
    final calc = Calculo(d.libro);
    return VistaInforme(
      titulo: tr('Movimientos del mes'),
      encabezado: tr('Movimientos, {0}', [_mes(mes)]),
      archivo: 'Movimientos_${_sufijo(mes)}.pdf',
      conFirmas: false,
      cifras: [
        (tr('Ingresos'), calc.ingresosDelMes(mes), false),
        (tr('Egresos'), -calc.egresosDelMes(mes), false),
      ],
      generar: (_, logo) => pdfMovimientos(d, mes, logo: logo),
    );
  }

  static VistaInforme departamentos(int mes) {
    final d = almacen.datos;
    final lista = Calculo(d.libro).departamentos(mes);
    return VistaInforme(
      titulo: tr('Balance por departamento'),
      encabezado: tr('Balance por departamento, {0}', [_mes(mes)]),
      archivo: 'Departamentos_${_sufijo(mes)}.pdf',
      cifras: [
        for (final s in lista) (s.depto.rotulo, s.saldo, false),
        (tr('Total'), lista.fold(0, (a, s) => a + s.saldo), true),
      ],
      generar: (f, logo) => pdfDepartamentos(d, mes, firmas: f, logo: logo),
    );
  }

  static VistaInforme anual() {
    final d = almacen.datos;
    final calc = Calculo(d.libro);
    final hasta = calc.ultimoMes;
    int suma(int Function(int) f) =>
        [for (var m = 1; m <= hasta; m++) f(m)].fold(0, (a, b) => a + b);
    return VistaInforme(
      titulo: tr('Resumen anual'),
      encabezado: tr('Resumen anual, año {0}', [d.activo]),
      archivo: 'Anual_${d.activo}.pdf',
      cifras: [
        (tr('Ingresos'), suma(calc.ingresosDelMes), false),
        (tr('Egresos'), -suma(calc.egresosDelMes), false),
        (tr('Enviado al campo'), suma((m) => calc.remesa(m).remitido), false),
        (tr('Por remitir al campo'), calc.pendiente(hasta), false),
        (tr('Dinero en caja y bancos'), calc.totalDinero(hasta), true),
      ],
      generar: (f, logo) => pdfResumenAnual(d, firmas: f, logo: logo),
    );
  }

  static VistaInforme conciliacion(String cuentaId, int mes) {
    final d = almacen.datos;
    final c = Calculo(d.libro).conciliacion(cuentaId, mes);
    return VistaInforme(
      titulo: tr('Conciliación bancaria'),
      encabezado: tr('Conciliación de {0}, {1}', [d.libro.nombreCuenta(cuentaId), _mes(mes)]),
      archivo: 'Conciliacion_${_sufijo(mes)}.pdf',
      cifras: [
        if (c.estadoCuenta != null) (tr('Según el banco'), c.estadoCuenta!, false),
        (tr('Depósitos en tránsito'), c.depositos, false),
        (tr('Pagos en tránsito'), -c.pagos, false),
        (tr('Según el libro'), c.libros, false),
        if (c.diferencia != null) (tr('Diferencia'), c.diferencia!, true),
      ],
      generar: (f, logo) => pdfConciliacion(d, cuentaId, mes, firmas: f, logo: logo),
    );
  }

  static String _mes(int mes) => mesAnio(mes, almacen.datos.activo);
  static String _sufijo(int mes) => '${almacen.datos.activo}_${mes.toString().padLeft(2, '0')}';

  @override
  State<VistaInforme> createState() => _VistaInformeState();
}

class _VistaInformeState extends State<VistaInforme> {
  late Firmas _firmas = widget.firmas;
  bool _ocupado = false;

  Future<void> _entregar({required bool compartir}) async {
    if (_ocupado) return;
    setState(() => _ocupado = true);
    try {
      final bytes = await widget.generar(_firmas, almacen.logo);
      if (!mounted) return;
      await (compartir
          ? compartirArchivo(context, widget.archivo, bytes, mimePdf)
          : guardarArchivo(context, widget.archivo, bytes));
    } catch (e) {
      if (mounted) aviso(context, tr('No se pudo generar el PDF: {0}', [mensajeError(e)]));
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: almacen,
    builder: (context, _) => Scaffold(
      appBar: AppBar(title: Text(widget.titulo)),
      body: CuerpoFormulario(
        pagina: widget.conFirmas,
        campos: [
          if (widget.conFirmas)
            Columnas(
              [
                Titulo(tr('Firmas')),
                SelectorFirmas(_firmas, (f) => setState(() => _firmas = f)),
                const SizedBox(height: 10),
              ],
              [if (dosColumnas(context)) const SizedBox(height: 20), _Hoja(widget, _firmas)],
            )
          else
            _Hoja(widget, _firmas),
        ],
        pie: Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: _ocupado ? null : () => _entregar(compartir: true),
                icon: const Icono(Iconos.compartir, tamano: 20),
                label: Text(_ocupado ? tr('Preparando…') : tr('Compartir PDF')),
              ),
            ),
            const SizedBox(width: 12),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 140),
              child: OutlinedButton(
                onPressed: _ocupado ? null : () => _entregar(compartir: false),
                child: FittedBox(fit: BoxFit.scaleDown, child: Text(tr('Guardar'))),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Tesorero y anciano firman siempre; las otras dos firmas se agregan si se piden.
class SelectorFirmas extends StatelessWidget {
  const SelectorFirmas(this.firmas, this.alCambiar, {super.key});
  final Firmas firmas;
  final ValueChanged<Firmas> alCambiar;

  @override
  Widget build(BuildContext context) {
    final d = almacen.datos;
    final faltan = [
      if (d.tesorero.trim().isEmpty) tr('tesorero'),
      if (d.anciano.trim().isEmpty) tr('primer anciano'),
    ];
    Widget opcion(String cargo, String nombre, bool valor, ValueChanged<bool> cambiar) =>
        SwitchListTile(
          title: Text(cargo),
          subtitle: Text(
            nombre.trim().isEmpty ? tr('Sin nombre en los datos de la iglesia') : nombre,
          ),
          value: valor,
          onChanged: cambiar,
        );
    return Grupo([
      Padding(
        padding: const EdgeInsets.all(16),
        child: Text(
          tr('Tesorero y primer anciano firman siempre. Agregue otra firma si se la piden.'),
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ),
      if (faltan.isNotEmpty)
        Renglon(
          tr('Falta el nombre de quien firma como {0}', [enumerar(faltan)]),
          icono: Iconos.advertencia,
          color: Theme.of(context).colorScheme.tertiary,
          nota: tr('Agréguelo en los datos de la iglesia'),
          alTocar: almacen.puede(Permiso.reglas)
              ? () => abrir(context, const FormIglesia())
              : null,
        ),
      opcion(
        tr('Mayordomía'),
        d.mayordomia,
        firmas.mayordomia,
        (v) => alCambiar(Firmas(mayordomia: v, diacono: firmas.diacono)),
      ),
      opcion(
        tr('Diácono'),
        d.diacono,
        firmas.diacono,
        (v) => alCambiar(Firmas(mayordomia: firmas.mayordomia, diacono: v)),
      ),
    ]);
  }
}

const _tinta = Color(0xFF16222F);
const _gris = Color(0xFF46535F);

/// Los cuatro renglones del encabezado, como salen en el papel.
class Membrete extends StatelessWidget {
  const Membrete({
    super.key,
    required this.iglesia,
    required this.ubicacion,
    required this.contacto,
    this.logo,
  });
  final String iglesia;
  final String ubicacion;
  final String contacto;
  final Uint8List? logo;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Row(
      children: [
        if (logo != null)
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Image.memory(
              logo!,
              width: 60,
              height: 60,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              semanticLabel: tr('Logo de la iglesia'),
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(tr(nombreOficial), style: t.titleSmall?.copyWith(fontSize: 13, color: _tinta)),
              Text(
                iglesia.trim().isEmpty ? tr('Nombre de la iglesia') : iglesia,
                style: t.titleMedium?.copyWith(fontSize: 18, color: const Color(0xFF13263F)),
              ),
              for (final linea in [ubicacion, contacto])
                if (linea.isNotEmpty)
                  Text(linea, style: t.bodySmall?.copyWith(fontSize: 12, color: _gris)),
            ],
          ),
        ),
      ],
    );
  }
}

/// El papel es blanco también en el tema oscuro.
class Papel extends StatelessWidget {
  const Papel({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) =>
      Container(color: Colors.white, padding: const EdgeInsets.all(18), child: child);
}

class _Hoja extends StatelessWidget {
  const _Hoja(this.v, this.firmas);
  final VistaInforme v;
  final Firmas firmas;

  @override
  Widget build(BuildContext context) {
    final d = almacen.datos;
    final t = Theme.of(context).textTheme;
    final base = t.bodyMedium?.copyWith(color: _tinta);
    return Papel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Membrete(
            iglesia: d.iglesia,
            ubicacion: d.ubicacion,
            contacto: d.contacto,
            logo: almacen.logo,
          ),
          const Divider(height: 28, thickness: 2, color: Color(0xFF13263F)),
          Text(v.encabezado, style: t.titleSmall?.copyWith(fontSize: 15, color: _tinta)),
          const SizedBox(height: 6),
          for (final (nombre, monto, fuerte) in v.cifras)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 7),
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: Color(0xFFCBD4DB))),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      nombre,
                      style: base?.copyWith(fontWeight: fuerte ? FontWeight.w600 : null),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    cifra(monto),
                    style: base?.copyWith(
                      fontWeight: fuerte ? FontWeight.w600 : null,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          if (v.conFirmas)
            LayoutBuilder(
              builder: (context, caja) => Wrap(
                spacing: 20,
                children: [
                  for (final (nombre, cargo) in firmas.de(d))
                    Container(
                      width: (caja.maxWidth - 20) / 2,
                      margin: const EdgeInsets.only(top: 44),
                      padding: const EdgeInsets.only(top: 5),
                      decoration: const BoxDecoration(
                        border: Border(top: BorderSide(color: _tinta)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (nombre.trim().isNotEmpty)
                            Text(
                              nombre,
                              style: t.titleSmall?.copyWith(fontSize: 13, color: _tinta),
                            ),
                          Text(cargo, style: t.bodySmall?.copyWith(fontSize: 12.5, color: _gris)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class InformeConteo extends StatelessWidget {
  const InformeConteo(this.c, {super.key});
  final Conteo c;
  @override
  Widget build(BuildContext context) {
    final sobres = totalSobres(c.fecha, conteo: c.id);
    return VistaInforme(
      titulo: tr('Conteo del culto'),
      encabezado: tr('Conteo de diezmos y ofrendas, {0}', [
        conAnio(diaDelMes(c.fecha), c.fecha.year),
      ]),
      archivo: 'Conteo_${fechaIso(c.fecha)}.pdf',
      firmas: const Firmas(diacono: true),
      cifras: [
        (tr('Efectivo'), c.efectivo, false),
        (tr('Transferencias'), c.transferencia, false),
        (tr('Cheques'), c.cheques, false),
        (tr('Contado'), c.total, true),
        (tr('Según los sobres'), sobres, false),
        (tr('Diferencia'), c.total - sobres, true),
      ],
      generar: (f, logo) => pdfConteo(almacen.datos, c, sobres, firmas: f, logo: logo),
    );
  }
}
