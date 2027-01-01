import 'package:flutter/material.dart';

import '../almacen.dart';
import '../contabilidad.dart';
import '../excel.dart';
import '../formato.dart';
import '../pdf.dart';
import 'comunes.dart';

class PantallaInformes extends StatelessWidget {
  const PantallaInformes({super.key});

  @override
  Widget build(BuildContext context) {
    final datos = almacen.datos;
    final mes = almacen.mes;
    final anio = datos.activo;
    final r = Calculo(datos.libro).remesa(mes);
    final sufijo = '${anio}_${mes.toString().padLeft(2, '0')}';

    Widget boton(IconData icono, String titulo, VoidCallback accion) => Card(
          child: ListTile(leading: Icon(icono), title: Text(titulo), onTap: accion),
        );

    return Scaffold(
      appBar: AppBar(title: const Text('Informes'), actions: [SelectorMes()]),
      body: ListView(
        padding: const EdgeInsets.all(8),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Remesa de ${periodo(mes, anio)}',
                      style: Theme.of(context).textTheme.titleMedium),
                  for (final f in [
                    ['Diezmos', rd(r.diezmos)],
                    ['Ofrendas para el campo', rd(r.ofrendasCampo)],
                    ['Misión Mundial', rd(r.mundial)],
                    ['Radio Amanecer', rd(r.radio)],
                    ['Total del mes', rd(r.total)],
                    ['Remitido', rd(r.remitido)],
                    ['Pendiente acumulado', rd(r.pendienteAcumulado)],
                  ])
                    Row(children: [Expanded(child: Text(f[0])), Text(f[1])]),
                ],
              ),
            ),
          ),
          boton(Icons.picture_as_pdf, 'Informe mensual de tesorería (PDF)',
              () => generarPdf(context, 'Informe_$sufijo.pdf', () => pdfInformeMensual(datos, mes))),
          boton(Icons.picture_as_pdf, 'Remesa a la Asociación/Misión (PDF)',
              () => generarPdf(context, 'Remesa_$sufijo.pdf', () => pdfRemesa(datos, mes))),
          boton(Icons.picture_as_pdf, 'Movimientos del mes (PDF)',
              () => generarPdf(context, 'Movimientos_$sufijo.pdf', () => pdfMovimientos(datos, mes))),
          boton(
              Icons.picture_as_pdf,
              'Balance por departamento (PDF)',
              () => generarPdf(
                  context, 'Departamentos_$sufijo.pdf', () => pdfDepartamentos(datos, mes))),
          boton(Icons.picture_as_pdf, 'Resumen anual (PDF)',
              () => generarPdf(context, 'Anual_$anio.pdf', () => pdfResumenAnual(datos))),
          boton(Icons.table_chart, 'Exportar el año completo a Excel', () async {
            try {
              final bytes = exportarExcel(datos);
              await entregarArchivo(context, 'Tesoreria_$anio.xlsx', bytes, mimeExcel);
            } catch (e) {
              if (context.mounted) aviso(context, 'No se pudo exportar: $e');
            }
          }),
        ],
      ),
    );
  }
}
