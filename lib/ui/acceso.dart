// Entrada con clave y pantallas de los perfiles que no son de tesorería.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../almacen.dart';
import '../contabilidad.dart';
import '../datos_app.dart';
import '../formato.dart';
import '../gestion.dart';
import '../idioma.dart';
import 'adaptable.dart';
import 'agenda.dart';
import 'comunes.dart';
import 'configuracion.dart';
import 'conteo.dart';
import 'gestion_local.dart';
import 'iconos.dart';
import 'libro.dart';

String _papel(String rol) => switch (rol) {
  'Conteo' => tr('Conteo del sábado'),
  'Revisión' => tr('Solo consulta'),
  _ => trDato(rol),
};

class Acceso extends StatelessWidget {
  const Acceso({super.key});
  @override
  Widget build(BuildContext context) => switch (almacen.rol) {
    'Conteo' => const _Auxiliar(),
    'Revisión' => const _Revision(),
    _ => const _Entrada(),
  };
}

class _Entrada extends StatelessWidget {
  const _Entrada();

  Future<void> _entrar(BuildContext context, String nombre) async {
    final v = await pedir(context, nombre, {
      'Clave': null,
    }, claves: {'Clave'}, boton: tr('Entrar'));
    if (v != null && context.mounted) {
      await intentar(context, () => almacen.entrar(nombre, v['Clave']!));
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = almacen.datos;
    final t = Theme.of(context).textTheme;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Marca.de(context).azul,
        body: ListView(
          padding: EdgeInsets.zero,
          children: [
            SafeArea(
              bottom: false,
              child: Padding(
                padding: margen(context, lado: 20, arriba: 16, abajo: 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const MarcaApp(tamano: 36),
                        const Spacer(),
                        IconButton(
                          tooltip: tr('Ajustes'),
                          color: Colors.white,
                          onPressed: () => abrir(context, const PantallaConfiguracion()),
                          icon: const Icono(Iconos.ajustes, color: Colors.white),
                        ),
                      ],
                    ),
                    const SizedBox(height: 56),
                    const LogoIglesia(tamano: 72),
                    if (almacen.logo != null) const SizedBox(height: 14),
                    Text(
                      d.iglesia.trim().isEmpty ? nombreApp : d.iglesia,
                      style: t.displayMedium?.copyWith(
                        color: Colors.white,
                        fontFamily: Marca.de(context).cifras,
                        height: 1.05,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      [
                        tr('Tesorería'),
                        if (d.distrito.trim().isNotEmpty) tr('Distrito {0}', [d.distrito.trim()]),
                      ].join(', '),
                      style: t.bodyLarge?.copyWith(color: suaveEnAzul),
                    ),
                  ],
                ),
              ),
            ),
            const BarraDosColores(0.55, alto: 44),
            Padding(
              padding: margen(context, arriba: 20, abajo: 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
                    child: Semantics(
                      header: true,
                      child: Text(
                        tr('¿Quién va a entrar?'),
                        style: t.titleMedium?.copyWith(color: Colors.white),
                      ),
                    ),
                  ),
                  Grupo([
                    for (final p in d.tipo('Perfil'))
                      Renglon(
                        p['nombre'],
                        inicial: Iniciales(p['nombre']),
                        nota: _papel(p['rol']),
                        alTocar: () => _entrar(context, p['nombre']),
                      ),
                  ]),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
                    child: Text(
                      tr('Cada persona entra con su clave. La app no usa internet.'),
                      style: t.bodySmall?.copyWith(color: suaveEnAzul),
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
}

List<Widget> _acciones(BuildContext context) => [
  IconButton(
    tooltip: tr('Ajustes'),
    onPressed: () => abrir(context, const PantallaConfiguracion()),
    icon: const Icono(Iconos.ajustes),
  ),
  IconButton(
    tooltip: tr('Cerrar sesión'),
    onPressed: almacen.salir,
    icon: const Icono(Iconos.salir),
  ),
  const SizedBox(width: 4),
];

class _Auxiliar extends StatelessWidget {
  const _Auxiliar();
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(almacen.usuario), actions: _acciones(context)),
    body: ListView(
      padding: margen(context),
      children: [
        Grupo([
          Renglon(
            tr('Registrar conteo de culto'),
            icono: Iconos.conteo,
            nota: tr('Billetes, monedas, cheques y transferencias'),
            alTocar: () => abrir(context, const FormConteo(auxiliar: true)),
          ),
          Renglon(
            tr('Mis tareas'),
            icono: Iconos.agenda,
            alTocar: () => abrir(context, const PantallaAgenda()),
          ),
        ]),
      ],
    ),
  );
}

class _Revision extends StatelessWidget {
  const _Revision();
  @override
  Widget build(BuildContext context) {
    final d = almacen.datos;
    final mes = almacen.mes;
    final calc = Calculo(d.libro);
    final r = calc.resumen(mes);
    String monto(Object? f) => f is Map && f['monto'] is int ? rd(f['monto']) : tr('sin monto');
    final cambios = d.tipo('Movimiento').where((x) => x['libro'] == d.activo).toList().reversed;
    final cierres = d.delAnio('Cierre').toList().reversed;
    return Scaffold(
      appBar: AppBar(title: Text(almacen.usuario), actions: _acciones(context)),
      body: ListView(
        padding: margen(context),
        children: [
          Row(
            children: [
              Expanded(child: Text(tr('Acumulado a {0}', [periodoEnFrase(mes, d.activo)]))),
              const SelectorMes(),
            ],
          ),
          TotalVista(tr('Dinero en caja y bancos'), r.dinero),
          Grupo([
            Renglon(tr('Ingresos'), monto: r.ingresos),
            Renglon(tr('Gastos'), monto: r.gastosIglesia),
            Renglon(tr('Por remitir'), monto: r.pendiente),
          ]),
          Titulo(tr('Saldo por departamento')),
          Grupo([
            for (final s in calc.departamentos(mes))
              Renglon(s.depto.rotulo, cola: Cifra(s.saldo, alerta: true)),
          ]),
          Titulo(tr('Cambios del libro')),
          if (cambios.isEmpty && cierres.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(tr('Sin cambios registrados.')),
            )
          else
            Grupo([
              for (final c in cierres)
                Renglon(
                  tr('{0} de {1}', [c['cerrado'] ? tr('Cierre') : tr('Reapertura'), c['periodo']]),
                  icono: Iconos.cierres,
                  nota: c['usuario'],
                ),
              for (final x in cambios)
                Renglon(
                  '${trDato(x['accion'])}, ${trDato(x['tabla'])}',
                  icono: Iconos.historial,
                  nota:
                      tr('{0}, {1}\n'
                      'De {2} a {3}', [x['usuario'], x['instante'].substring(0, 10), monto(x['anterior']), monto(x['actual'])]),
                ),
            ]),
        ],
      ),
    );
  }
}
