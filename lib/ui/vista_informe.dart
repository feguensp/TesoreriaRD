// Vista previa de un informe: firmas, membrete y cifras principales antes de entregar el PDF.
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../almacen.dart';
import '../contabilidad.dart';
import '../formato.dart';
import '../gestion.dart';
import '../modelos.dart';
import '../pdf.dart';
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
      titulo: 'Informe mensual',
      encabezado: 'Informe mensual de tesorería, ${_mes(mes)}',
      archivo: 'Informe_${_sufijo(mes)}.pdf',
      cifras: [
        ('Dinero al iniciar', calc.dineroAlIniciar(mes), false),
        ('Ingresos', calc.ingresosDelMes(mes), false),
        ('Egresos', -calc.egresosDelMes(mes), false),
        ('Dinero al cerrar', r.dinero, true),
        ('Fondos de la iglesia', r.fondos, false),
        ('Por remitir al campo', r.pendiente, false),
      ],
      generar: (f, logo) => pdfInformeMensual(d, mes, firmas: f, logo: logo),
    );
  }

  static VistaInforme remesa(int mes) {
    final d = almacen.datos;
    final r = Calculo(d.libro).remesa(mes);
    return VistaInforme(
      titulo: 'Remesa al campo',
      encabezado: 'Remesa al campo, ${_mes(mes)}',
      archivo: 'Remesa_${_sufijo(mes)}.pdf',
      cifras: [
        ('Pendiente de antes', r.pendienteAcumulado - r.total + r.remitido, false),
        ('Diezmos del mes', r.diezmos, false),
        ('Ofrendas para el campo', r.ofrendasCampo, false),
        ('Misión Mundial', r.mundial, false),
        ('Radio Amanecer', r.radio, false),
        ('Enviado en el mes', -r.remitido, false),
        ('Total por enviar', r.pendienteAcumulado, true),
      ],
      generar: (f, logo) => pdfRemesa(d, mes, firmas: f, logo: logo),
    );
  }

  static VistaInforme movimientos(int mes) {
    final d = almacen.datos;
    final calc = Calculo(d.libro);
    return VistaInforme(
      titulo: 'Movimientos del mes',
      encabezado: 'Movimientos, ${_mes(mes)}',
      archivo: 'Movimientos_${_sufijo(mes)}.pdf',
      conFirmas: false,
      cifras: [
        ('Ingresos', calc.ingresosDelMes(mes), false),
        ('Egresos', -calc.egresosDelMes(mes), false),
      ],
      generar: (_, logo) => pdfMovimientos(d, mes, logo: logo),
    );
  }

  static VistaInforme departamentos(int mes) {
    final d = almacen.datos;
    final lista = Calculo(d.libro).departamentos(mes);
    return VistaInforme(
      titulo: 'Balance por departamento',
      encabezado: 'Balance por departamento, ${_mes(mes)}',
      archivo: 'Departamentos_${_sufijo(mes)}.pdf',
      cifras: [
        for (final s in lista) (s.depto.nombre, s.saldo, false),
        ('Total', lista.fold(0, (a, s) => a + s.saldo), true),
      ],
      generar: (f, logo) => pdfDepartamentos(d, mes, firmas: f, logo: logo),
    );
  }

  static VistaInforme anual() {
    final d = almacen.datos;
    final calc = Calculo(d.libro);
    final hasta = calc.ultimoMes;
    int suma(int Function(int) f) => [for (var m = 1; m <= hasta; m++) f(m)].fold(0, (a, b) => a + b);
    return VistaInforme(
      titulo: 'Resumen anual',
      encabezado: 'Resumen anual, año ${d.activo}',
      archivo: 'Anual_${d.activo}.pdf',
      cifras: [
        ('Ingresos', suma(calc.ingresosDelMes), false),
        ('Egresos', -suma(calc.egresosDelMes), false),
        ('Enviado al campo', suma((m) => calc.remesa(m).remitido), false),
        ('Por remitir al campo', calc.pendiente(hasta), false),
        ('Dinero en caja y bancos', calc.totalDinero(hasta), true),
      ],
      generar: (f, logo) => pdfResumenAnual(d, firmas: f, logo: logo),
    );
  }

  static VistaInforme conciliacion(String cuentaId, int mes) {
    final d = almacen.datos;
    final c = Calculo(d.libro).conciliacion(cuentaId, mes);
    return VistaInforme(
      titulo: 'Conciliación bancaria',
      encabezado: 'Conciliación de ${d.libro.nombreCuenta(cuentaId)}, ${_mes(mes)}',
      archivo: 'Conciliacion_${_sufijo(mes)}.pdf',
      cifras: [
        if (c.estadoCuenta != null) ('Según el banco', c.estadoCuenta!, false),
        ('Depósitos en tránsito', c.depositos, false),
        ('Pagos en tránsito', -c.pagos, false),
        ('Según el libro', c.libros, false),
        if (c.diferencia != null) ('Diferencia', c.diferencia!, true),
      ],
      generar: (f, logo) => pdfConciliacion(d, cuentaId, mes, firmas: f, logo: logo),
    );
  }

  static String _mes(int mes) => '${meses[mes - 1].toLowerCase()} de ${almacen.datos.activo}';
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
      if (mounted) aviso(context, 'No se pudo generar el PDF: ${mensajeError(e)}');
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
        campos: [
          if (widget.conFirmas) ...[
            const Titulo('Firmas'),
            SelectorFirmas(_firmas, (f) => setState(() => _firmas = f)),
            const SizedBox(height: 10),
          ],
          _Hoja(widget, _firmas),
        ],
        pie: Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: _ocupado ? null : () => _entregar(compartir: true),
                icon: const Icono(Iconos.compartir, tamano: 20),
                label: Text(_ocupado ? 'Preparando…' : 'Compartir PDF'),
              ),
            ),
            const SizedBox(width: 12),
            OutlinedButton(
              onPressed: _ocupado ? null : () => _entregar(compartir: false),
              child: const Text('Guardar'),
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
      if (d.tesorero.trim().isEmpty) 'el tesorero',
      if (d.anciano.trim().isEmpty) 'el anciano',
    ];
    Widget opcion(String cargo, String nombre, bool valor, ValueChanged<bool> cambiar) =>
        SwitchListTile(
          title: Text(cargo),
          subtitle: Text(nombre.trim().isEmpty ? 'Sin nombre en los datos de la iglesia' : nombre),
          value: valor,
          onChanged: cambiar,
        );
    return Grupo([
      Padding(
        padding: const EdgeInsets.all(16),
        child: Text(
          'Tesorero y anciano firman siempre. Agregue otra firma si se la piden.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ),
      if (faltan.isNotEmpty)
        Renglon(
          'Falta el nombre de quien firma como ${faltan.map((f) => f.substring(3)).join(' y ')}',
          icono: Iconos.advertencia,
          color: Theme.of(context).colorScheme.tertiary,
          nota: 'Agréguelo en los datos de la iglesia',
          alTocar: () => abrir(context, const FormIglesia()),
        ),
      opcion(
        'Mayordomía',
        d.mayordomia,
        firmas.mayordomia,
        (v) => alCambiar(Firmas(mayordomia: v, diacono: firmas.diacono)),
      ),
      opcion(
        'Diácono',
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
              semanticLabel: 'Logo de la iglesia',
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(nombreOficial, style: t.titleSmall?.copyWith(fontSize: 13, color: _tinta)),
              Text(
                iglesia.trim().isEmpty ? 'Nombre de la iglesia' : iglesia,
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
                            Text(nombre, style: t.titleSmall?.copyWith(fontSize: 13, color: _tinta)),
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
      titulo: 'Conteo del culto',
      encabezado: 'Conteo de diezmos y ofrendas, ${diaDelMes(c.fecha)} de ${c.fecha.year}',
      archivo: 'Conteo_${fechaIso(c.fecha)}.pdf',
      firmas: const Firmas(diacono: true),
      cifras: [
        ('Efectivo', c.efectivo, false),
        ('Transferencias', c.transferencia, false),
        ('Cheques', c.cheques, false),
        ('Contado', c.total, true),
        ('Según los sobres', sobres, false),
        ('Diferencia', c.total - sobres, true),
      ],
      generar: (f, logo) => pdfConteo(almacen.datos, c, sobres, firmas: f, logo: logo),
    );
  }
}
