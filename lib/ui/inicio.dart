import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../agenda.dart';
import '../almacen.dart';
import '../animaciones.dart';
import '../contabilidad.dart';
import '../formato.dart';
import '../gestion.dart';
import '../idioma.dart';
import '../permisos.dart';
import 'adaptable.dart';
import 'agenda.dart';
import 'ajustes.dart';
import 'analisis.dart';
import 'comunes.dart';
import 'conciliacion.dart';
import 'formularios.dart';
import 'iconos.dart';
import 'iglesia.dart';
import 'navegacion.dart';
import 'respaldo.dart';

class PantallaInicio extends StatelessWidget {
  const PantallaInicio({super.key});

  @override
  Widget build(BuildContext context) {
    final colores = Theme.of(context).colorScheme;
    final textos = Theme.of(context).textTheme;
    final d = almacen.datos;
    final l = d.libro;
    final mes = almacen.mes;
    final calc = Calculo(l);
    final hoy = dia(DateTime.now());

    final respaldo = d.ultimoRespaldo;
    final hayDatos = l.ingresos.isNotEmpty || l.egresos.isNotEmpty;
    final dias = respaldo == null ? 0 : DateTime.now().difference(respaldo).inDays;
    // El respaldo ya tiene su propia línea.
    final alertas = d.pendientesAutomaticos(DateTime.now(), mes).where((a) => a != alertaRespaldo);
    final citas = d.agenda(mover(hoy, 6));

    Widget pendiente(
      Dibujo icono,
      String texto,
      VoidCallback alTocar, {
      String? nota,
      Color? color,
    }) => Renglon(texto, icono: icono, nota: nota, color: color, alTocar: alTocar);

    final porHacer = [
      if (d.iglesia.trim().isEmpty && almacen.puede(Permiso.reglas))
        pendiente(
          Iconos.iglesia,
          tr('Completar los datos de la iglesia'),
          () => abrir(context, const FormIglesia()),
          nota: tr('Salen en los informes y recibos'),
        ),
      for (final lote in d.delAnio('Lote'))
        for (final caja in (lote['cajas'] as Map).keys)
          if (d.porDepositar(lote, caja) > 0)
            pendiente(
              Iconos.banco,
              tr('Depositar la ofrenda del {0}', [diaDelMes(DateTime.parse(lote['fecha']))]),
              () => irAlLibro(context, VistaLibro.cultos),
              nota: tr('{0} en {1}', [rd(d.porDepositar(lote, caja)), l.nombreCuenta(caja)]),
            ),
      for (final s in calc.departamentos(mes))
        if (s.saldo < 0)
          pendiente(
            Iconos.advertencia,
            tr('{0} está sobregirado', [s.depto.rotulo]),
            () => almacen.puede(Permiso.registrar)
                ? abrir(context, FormTrasladoDepto(hacia: s.depto.id))
                : irAlLibro(context, VistaLibro.fondos),
            nota: tr('Le faltan {0}', [rd(-s.saldo)]),
            color: colores.error,
          ),
      for (final c in l.cuentas)
        if (calc.saldoCuenta(c.id, mes) < 0)
          pendiente(
            Iconos.advertencia,
            tr('{0} tiene saldo negativo', [c.rotulo]),
            () => abrir(context, const ListaConfig(Tipo.cuentas)),
            nota: tr('Le faltan {0}', [rd(-calc.saldoCuenta(c.id, mes))]),
            color: colores.error,
          ),
      for (final c in l.cuentas.where((c) => c.esBanco))
        if (calc.conciliacion(c.id, mes).estado == 'REVISAR')
          pendiente(
            Iconos.banco,
            tr('Revisar la conciliación de {0}', [c.rotulo]),
            () => abrir(context, PantallaConciliacion(cuentaId: c.id)),
          ),
      if (almacen.puede(Permiso.administrar) && hayDatos && (respaldo == null || dias >= 7))
        pendiente(
          Iconos.respaldo,
          tr('Hacer un respaldo'),
          () => abrir(context, const PantallaRespaldo()),
          nota: respaldo == null
              ? tr('Todavía no ha hecho ninguno')
              : tr('El último fue hace {0} días', [dias]),
        ),
      if (alertas.isNotEmpty)
        pendiente(
          Iconos.pendientes,
          alertas.length == 1
              ? tr('1 alerta del mes')
              : tr('{0} alertas del mes', [alertas.length]),
          () => abrir(context, const PantallaAgenda(vista: 'Alertas')),
          nota: trDato(alertas.first),
        ),
    ];

    final lados = EdgeInsets.symmetric(horizontal: orilla(context, pagina: true));
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          ColoredBox(
            color: Marca.de(context).azul,
            child: SafeArea(
              bottom: false,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 16, 0) + lados,
                    child: Row(
                      children: [
                        const MarcaApp(),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            d.iglesia.trim().isEmpty ? tr('Su iglesia') : d.iglesia,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: textos.titleMedium?.copyWith(color: Colors.white),
                          ),
                        ),
                        const SizedBox(width: 8),
                        const SelectorMes(enAzul: true),
                      ],
                    ),
                  ),
                  BarraCuadre(calc.resumen(mes)),
                ],
              ),
            ),
          ),
          Padding(
            padding: margen(context, arriba: 0, abajo: 0, pagina: true),
            child: Aparecer((mes, d.activo), child: Columnas(
              [
                Titulo(tr('Por hacer')),
                if (porHacer.isEmpty)
                  Grupo([Renglon(tr('Todo está al día'), icono: Iconos.listo)])
                else
                  Grupo(porHacer),
              ],
              [
                Titulo(
                  tr('Agenda'),
                  accion: tr('Ver todo'),
                  alTocar: () => abrir(context, const PantallaAgenda()),
                ),
                Grupo([
                  if (citas.isEmpty)
                    Renglon(
                      tr('Nada para los próximos 7 días'),
                      icono: Iconos.agenda,
                      alTocar: () => abrir(context, const PantallaAgenda()),
                    ),
                  for (final c in citas.take(3))
                    Renglon(
                      trDato(c.titulo),
                      inicial: _Fecha(c.vence, vencida: c.vence.isBefore(hoy)),
                      nota: [
                        if (c.vence.isBefore(hoy)) tr('Vencida') else if (c.vence == hoy) tr('Hoy'),
                        if (c.clase != 'Tarea' && d.sugerencia(c) != 0) rd(d.sugerencia(c)),
                        trDato(c.situacion(hoy)),
                      ].take(2).join(', '),
                      alTocar: () => abrir(context, const PantallaAgenda()),
                    ),
                ]),
                Titulo(tr('En {0}', [mesEnFrase(mes)])),
                Grupo([
                  Renglon(tr('Ingresos'), monto: calc.ingresosDelMes(mes)),
                  Renglon(tr('Egresos'), monto: calc.egresosDelMes(mes)),
                  Renglon(
                    tr('Ver análisis del año'),
                    fuerte: true,
                    alTocar: () => abrir(context, const PantallaAnalisis()),
                  ),
                ]),
              ],
            )),
          ),
        ],
      ),
    );
  }
}

class _Fecha extends StatelessWidget {
  const _Fecha(this.fecha, {required this.vencida});
  final DateTime fecha;
  final bool vencida;
  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final color = vencida ? Theme.of(context).colorScheme.error : null;
    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 40),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('${fecha.day}', style: textos.titleLarge?.copyWith(fontSize: 20, color: color)),
          Text(mesCorto(fecha.month), style: textos.bodySmall?.copyWith(color: color)),
        ],
      ),
    );
  }
}

/// Dinero = fondos de la iglesia + por remitir. La barra muestra de quién es cada parte.
class BarraCuadre extends StatelessWidget {
  const BarraCuadre(this.r, {super.key});
  final Resumen r;

  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    final cifras = Marca.de(context).cifras;
    final diferencia = r.dinero - r.pendiente - r.fondos;
    final fondos = r.fondos < 0 ? 0 : r.fondos;
    final pendiente = r.pendiente < 0 ? 0 : r.pendiente;
    final hay = fondos + pendiente > 0;
    const jade = Color(0xFF8EE6CF), oro = Color(0xFFFFD182), rojo = Color(0xFFFF9F96);

    Widget parte(String nombre, int monto, Color color, {bool fin = false}) => Expanded(
      child: Column(
        crossAxisAlignment: fin ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Text(
            nombre,
            textAlign: fin ? TextAlign.end : null,
            style: textos.bodyMedium?.copyWith(color: color),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Cifra(monto, tamano: 22, color: Colors.white),
          ),
        ],
      ),
    );

    // La barra y los textos siguen el margen de la página.
    final lados = EdgeInsets.symmetric(horizontal: orilla(context, pagina: true));
    return ColoredBox(
      color: Marca.de(context).azul,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 16) + lados,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        tr('Dinero en caja y bancos'),
                        style: textos.bodyMedium?.copyWith(color: suaveEnAzul),
                      ),
                    ),
                    if (r.cuadrado) ...[
                      const Icono(Iconos.listo, tamano: 18, color: Colors.white),
                      const SizedBox(width: 6),
                      Text(tr('Cuadrado'), style: textos.titleSmall?.copyWith(color: Colors.white)),
                    ],
                  ],
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text.rich(
                    TextSpan(
                      text: 'RD\$ ',
                      style: TextStyle(
                        fontFamily: cifras,
                        fontSize: 24,
                        fontWeight: FontWeight.w600,
                        color: suaveEnAzul,
                      ),
                      children: [
                        TextSpan(
                          text: cifra(r.dinero),
                          style: textos.displayLarge?.copyWith(
                            fontFamily: cifras,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (!r.cuadrado)
                  Row(
                    children: [
                      const Icono(Iconos.error, tamano: 20, color: rojo),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          tr('Descuadrado por {0}. Revise los saldos iniciales.', [rd(diferencia)]),
                          style: textos.titleSmall?.copyWith(color: rojo),
                        ),
                      ),
                      TextButton(
                        style: TextButton.styleFrom(foregroundColor: Colors.white),
                        onPressed: () => abrir(context, const ListaConfig(Tipo.cuentas)),
                        child: Text(tr('Revisar')),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20) + lados,
            child: hay
                ? BarraDosColores(
                    fondos / (fondos + pendiente),
                    alto: BarraDosColores.altoBalance,
                    radio: BarraDosColores.radioBalance,
                  )
                : Container(
                    height: BarraDosColores.altoBalance,
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E3655),
                      borderRadius: BorderRadius.circular(BarraDosColores.radioBalance),
                    ),
                  ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 20) + lados,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                parte(tr('De la iglesia'), r.fondos, jade),
                const SizedBox(width: 12),
                parte(tr('Por remitir al campo'), r.pendiente, oro, fin: true),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
