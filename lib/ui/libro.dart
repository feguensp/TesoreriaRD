import 'package:flutter/material.dart';

import '../almacen.dart';
import '../animaciones.dart';
import '../contabilidad.dart';
import '../formato.dart';
import '../gestion.dart';
import '../idioma.dart';
import '../modelos.dart';
import '../permisos.dart';
import 'adaptable.dart';
import 'ajustes.dart';
import 'comunes.dart';
import 'conciliacion.dart';
import 'cultos.dart';
import 'departamentos.dart';
import 'formularios.dart';
import 'iconos.dart';
import 'movimientos.dart';
import 'navegacion.dart';

class PantallaLibro extends StatelessWidget {
  const PantallaLibro({super.key});

  @override
  Widget build(BuildContext context) => SafeArea(
    bottom: false,
    child: Column(
      children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: orilla(context)),
          child: Column(
            children: [
              CabeceraPagina(tr('Libro'), derecha: const SelectorMes()),
              Segmentos(
                {
                  VistaLibro.movimientos: tr('Movimientos'),
                  VistaLibro.fondos: tr('Fondos'),
                  VistaLibro.cuentas: tr('Cuentas'),
                  VistaLibro.cultos: tr('Cultos'),
                },
                navegacion.vista,
                (v) => navegacion.ir(Navegacion.libro, v),
              ),
            ],
          ),
        ),
        Expanded(
          // Sin «const»: cada vista se redibuja cuando cambian los datos.
          child: Aparecer(
            (navegacion.vista, almacen.mes, almacen.datos.activo),
            child: switch (navegacion.vista) {
              VistaLibro.movimientos => VistaMovimientos(),
              VistaLibro.fondos => VistaFondos(),
              VistaLibro.cuentas => VistaCuentas(),
              VistaLibro.cultos => VistaCultos(),
            },
          ),
        ),
      ],
    ),
  );
}

/// Total grande al inicio de una vista.
class TotalVista extends StatelessWidget {
  const TotalVista(this.titulo, this.centavos, {super.key, this.accion});
  final String titulo;
  final int centavos;
  final Widget? accion;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 8, 4, 16),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(titulo, style: Theme.of(context).textTheme.bodyMedium),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Cifra(centavos, tamano: 29, moneda: true, alerta: true),
              ),
            ],
          ),
        ),
        ?accion,
      ],
    ),
  );
}

class VistaCuentas extends StatelessWidget {
  const VistaCuentas({super.key});

  @override
  Widget build(BuildContext context) {
    final d = almacen.datos;
    final l = d.libro;
    final mes = almacen.mes;
    final calc = Calculo(l);
    final colores = Theme.of(context).colorScheme;

    Widget fila(Cuenta cuenta) {
      String? nota;
      Color? color;
      if (cuenta.esBanco) {
        final c = calc.conciliacion(cuenta.id, mes);
        final faltan = c.partidas.length;
        if (c.estado == 'CONCILIADO') {
          nota = tr('Conciliado en {0}', [mesEnFrase(mes)]);
        } else if (c.estado == 'REVISAR') {
          nota = tr('No coincide con el banco por {0}', [cifra(c.diferencia ?? 0)]);
          color = colores.error;
        } else if (faltan > 0) {
          nota = faltan == 1
              ? tr('1 partida sin conciliar')
              : tr('{0} partidas sin conciliar', [faltan]);
          color = colores.tertiary;
        }
      } else {
        var falta = 0;
        for (final lote in d.delAnio('Lote')) {
          if ((lote['cajas'] as Map).containsKey(cuenta.id))
            falta += d.porDepositar(lote, cuenta.id);
        }
        if (falta > 0) nota = tr('Tiene {0} por depositar', [cifra(falta)]);
      }
      return Renglon(
        cuenta.rotulo,
        icono: iconoCuenta(cuenta),
        nota: nota,
        colorNota: color,
        cola: Cifra(calc.saldoCuenta(cuenta.id, mes), alerta: true),
        alTocar: cuenta.esBanco
            ? () => abrir(context, PantallaConciliacion(cuentaId: cuenta.id))
            : null,
      );
    }

    return ListView(
      padding: margen(context, arriba: 0),
      children: [
        TotalVista(tr('Dinero en caja y bancos'), calc.totalDinero(mes)),
        for (final (titulo, banco) in [(tr('Efectivo'), false), (tr('Bancos'), true)])
          if (l.cuentas.any((c) => c.esBanco == banco)) ...[
            Titulo(titulo),
            Grupo([
              for (final c in l.cuentas.where((c) => c.esBanco == banco)) fila(c),
              if (banco && l.cuentas.any((c) => c.sinTipo))
                Renglon(
                  tr('Falta elegir el tipo'),
                  icono: Iconos.informacion,
                  nota: enumerar([for (final c in l.cuentas) if (c.sinTipo) c.rotulo]),
                  alTocar: () => abrir(context, const ListaConfig(Tipo.cuentas)),
                ),
            ]),
          ],
        const SizedBox(height: 12),
        if (almacen.puede(Permiso.registrar)) Pareja(
          FilledButton(
            onPressed: () => abrir(context, const PantallaConciliacion()),
            child: Text(tr('Conciliar')),
          ),
          OutlinedButton(
            onPressed: () => abrir(context, const FormTrasladoCuenta()),
            child: Text(tr('Mover dinero')),
          ),
        ),
      ],
    );
  }
}
