import 'package:flutter/material.dart';

import '../almacen.dart';
import '../contabilidad.dart';
import '../excel.dart';
import '../formato.dart';
import '../gestion.dart';
import '../modelos.dart';
import 'analisis.dart';
import 'cierre.dart';
import 'comunes.dart';
import 'gestion_local.dart';
import 'iconos.dart';
import 'vista_informe.dart';

class PantallaInformes extends StatelessWidget {
  const PantallaInformes({super.key});

  Future<void> _excel(BuildContext context) async {
    try {
      final d = almacen.datos;
      await entregarArchivo(context, 'Tesoreria_${d.activo}.xlsx', exportarExcel(d), mimeExcel);
    } catch (e) {
      if (context.mounted) aviso(context, 'No se pudo exportar: ${mensajeError(e)}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = almacen.datos;
    final mes = almacen.mes;
    final porEnviar = Calculo(d.libro).remesa(mes).pendienteAcumulado;
    Widget informe(String titulo, String nota, VistaInforme Function() vista) =>
        Renglon(titulo, icono: Iconos.pdf, nota: nota, alTocar: () => abrir(context, vista()));
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          const CabeceraPagina('Informes', derecha: SelectorMes()),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const _TarjetaCierre(),
                Titulo('De ${meses[mes - 1].toLowerCase()}'),
                Grupo([
                  informe(
                    'Informe mensual',
                    'Para la junta, con firmas',
                    () => VistaInforme.mensual(mes),
                  ),
                  informe(
                    'Remesa al campo',
                    porEnviar > 0 ? '${rd(porEnviar)} por enviar' : 'Nada por enviar',
                    () => VistaInforme.remesa(mes),
                  ),
                  informe(
                    'Movimientos del mes',
                    'Ingresos, egresos y traslados',
                    () => VistaInforme.movimientos(mes),
                  ),
                  informe(
                    'Balance por departamento',
                    'Saldo de los ${d.libro.departamentos.length} departamentos',
                    () => VistaInforme.departamentos(mes),
                  ),
                ]),
                Titulo('Del año ${d.activo}'),
                Grupo([
                  Renglon(
                    'Resumen anual',
                    icono: Iconos.pdf,
                    alTocar: () => abrir(context, VistaInforme.anual()),
                  ),
                  Renglon(
                    'Análisis y gráficos',
                    icono: Iconos.analisis,
                    alTocar: () => abrir(context, const PantallaAnalisis()),
                  ),
                  Renglon(
                    'Presupuesto y ejecución',
                    icono: Iconos.presupuesto,
                    alTocar: () => abrir(context, const GestionLocal(Seccion.presupuesto)),
                  ),
                  Renglon(
                    'Libro completo en Excel',
                    icono: Iconos.excel,
                    alTocar: () => _excel(context),
                  ),
                ]),
                const Titulo('De una persona'),
                Grupo([
                  Renglon(
                    'Estado de aportes',
                    icono: Iconos.persona,
                    nota: 'Diezmos y ofrendas de un aportante',
                    alTocar: () => abrir(context, const GestionLocal(Seccion.aportes)),
                  ),
                ]),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TarjetaCierre extends StatelessWidget {
  const _TarjetaCierre();
  @override
  Widget build(BuildContext context) {
    final d = almacen.datos;
    final mes = almacen.mes;
    final nombre = meses[mes - 1].toLowerCase();
    final cerrado = d.cerrado(periodoId(d.activo, mes));
    final pasos = pasosDelCierre(d, mes);
    final falta = pasos.where((p) => !p.hecho).firstOrNull;
    final t = Theme.of(context).textTheme;
    return Material(
      color: Marca.de(context).azul,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => abrir(context, const PantallaCierre()),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          cerrado ? '${meses[mes - 1]} está cerrado' : 'Cerrar $nombre',
                          style: t.titleLarge?.copyWith(color: Colors.white),
                        ),
                        Text(
                          cerrado ? 'Ver el informe archivado' : 'Sigue: ${falta?.sigue ?? ''}',
                          style: t.bodyMedium?.copyWith(color: suaveEnAzul),
                        ),
                      ],
                    ),
                  ),
                  const Icono(Iconos.siguiente, tamano: 20, color: Colors.white),
                ],
              ),
              const SizedBox(height: 14),
              ExcludeSemantics(
                child: Row(
                  children: [
                    for (final (i, p) in pasos.indexed)
                      Expanded(
                        child: Container(
                          height: 6,
                          margin: EdgeInsets.only(left: i == 0 ? 0 : 5),
                          decoration: BoxDecoration(
                            color: p.hecho || cerrado ? Colors.white : const Color(0xFF43597A),
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
