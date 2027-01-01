import 'package:flutter/material.dart';

import '../almacen.dart';
import '../contabilidad.dart';
import '../excel.dart';
import '../formato.dart';
import '../gestion.dart';
import '../idioma.dart';
import '../modelos.dart';
import 'adaptable.dart';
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
      if (context.mounted) aviso(context, tr('No se pudo exportar: {0}', [mensajeError(e)]));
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
        padding: margen(context, lado: 0, arriba: 0, pagina: true),
        children: [
          CabeceraPagina(tr('Informes'), derecha: const SelectorMes()),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const _TarjetaCierre(),
                Columnas(
                  [
                    Titulo(tr('De {0}', [mesEnFrase(mes)])),
                    Grupo([
                      informe(
                        tr('Informe mensual'),
                        tr('Para la junta, con firmas'),
                        () => VistaInforme.mensual(mes),
                      ),
                      informe(
                        tr('Remesa al campo'),
                        porEnviar > 0
                            ? tr('{0} por enviar', [rd(porEnviar)])
                            : tr('Nada por enviar'),
                        () => VistaInforme.remesa(mes),
                      ),
                      informe(
                        tr('Movimientos del mes'),
                        tr('Ingresos, egresos y traslados'),
                        () => VistaInforme.movimientos(mes),
                      ),
                      informe(
                        tr('Balance por departamento'),
                        tr('Saldo de los {0} departamentos', [d.libro.departamentos.length]),
                        () => VistaInforme.departamentos(mes),
                      ),
                    ]),
                  ],
                  [
                    Titulo(tr('Del año {0}', [d.activo])),
                    Grupo([
                      Renglon(
                        tr('Resumen anual'),
                        icono: Iconos.pdf,
                        alTocar: () => abrir(context, VistaInforme.anual()),
                      ),
                      Renglon(
                        tr('Análisis y gráficos'),
                        icono: Iconos.analisis,
                        alTocar: () => abrir(context, const PantallaAnalisis()),
                      ),
                      Renglon(
                        tr('Presupuesto y ejecución'),
                        icono: Iconos.presupuesto,
                        alTocar: () => abrir(context, const GestionLocal(Seccion.presupuesto)),
                      ),
                      Renglon(
                        tr('Libro completo en Excel'),
                        icono: Iconos.excel,
                        alTocar: () => _excel(context),
                      ),
                    ]),
                    Titulo(tr('De una persona')),
                    Grupo([
                      Renglon(
                        tr('Estado de aportes'),
                        icono: Iconos.persona,
                        nota: tr('Diezmos y ofrendas de un aportante'),
                        alTocar: () => abrir(context, const GestionLocal(Seccion.aportes)),
                      ),
                    ]),
                  ],
                ),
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
    final nombre = mesEnFrase(mes);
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
                          cerrado
                              ? tr('{0} está cerrado', [meses[mes - 1]])
                              : tr('Cerrar {0}', [nombre]),
                          style: t.titleLarge?.copyWith(color: Colors.white),
                        ),
                        Text(
                          cerrado
                              ? tr('Ver el informe archivado')
                              : tr('Sigue: {0}', [falta?.sigue ?? '']),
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
