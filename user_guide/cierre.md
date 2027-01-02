# Cierre mensual e informes

[Guía de usuario](README.md) · [Guardar un respaldo](respaldo.md)

Abra **Informes**, compruebe el mes y toque **Cerrar** junto al nombre del mes. La pantalla permite revisar cinco pasos antes de confirmar el cierre. Solo el tesorero puede cerrar o reabrir un mes.

## 1. Contar los cultos

Toque **Ver los cultos**. Compruebe que cada [conteo esté cuadrado con sus sobres](cultos.md) y revise el efectivo pendiente de depósito.

## 2. Conciliar los bancos

Abra cada banco y compare el saldo del estado de cuenta con el libro. Puede [importar un CSV o marcar las partidas a mano](bancos.md). Revise las operaciones en tránsito antes de seguir.

## 3. Cotejar con el campo

1. Toque **Cotejar las semanas → Comparar con el campo**.
2. Seleccione el primer día del intervalo de siete días. Elija el concepto, escriba el código del campo y el importe que figura en el reporte del campo.
3. Guarde y compare **Libro** y **Campo**. Si hay diferencias, compruebe fechas, conceptos e importes. Repita por concepto y semana. Use un código distinto para cada concepto de la semana.
4. Si corrigió un ingreso, vuelva a cotejarlo. **Exportar la semana del…** genera un CSV con la última comparación de cada concepto, sin nombres de aportantes.

La comparación es manual. La app no se conecta a Ecclesia 7.

## 4. Enviar la remesa

Consulte **Informes → Remesa al campo**. Revise el pendiente anterior, los importes del mes, lo enviado y el total por enviar. La app registra el pago realizado fuera de ella.

1. En el libro del año del pago, toque **Registrar el pago** en el cierre o **+ → Pagar la remesa al campo**. Indique la fecha real, cuenta, método, importe y comprobante. Revise el impuesto y toque **Guardar pago**. Si el egreso ya existe, pase al siguiente paso.
2. En **Enviar la remesa → Pagos y acuses del campo → Aplicar pago**, seleccione el egreso, el período al que corresponde y el comprobante. Guarde. Cada egreso se aplica una sola vez.
3. Cuando responda el campo, vuelva a **Pagos y acuses del campo**, localice el pago y use **Registrar acuse**. Escriba la confirmación recibida.

**Ejemplo.** Si paga en enero la remesa de diciembre, registre el egreso en enero y aplíquelo al período de diciembre. Use un egreso por período y comprobante. El impuesto bancario de la remesa corresponde a Gastos generales.

## 5. Revisar el informe y cerrar

1. En **Revisar el informe y cerrar**, seleccione las firmas y toque **Revisar el informe**. Verifique el saldo inicial, ingresos, egresos, saldo final y distribución entre iglesia y campo.
2. Revise los pasos pendientes. Si el libro está descuadrado, [compruebe los saldos iniciales](configuracion.md). Complete las [tareas obligatorias](agenda.md) pendientes. Ambos problemas impiden cerrar.
3. Vuelva al cierre, toque **Cerrar** con el nombre del mes y confirme **Cerrar el mes**. La app archiva el PDF y protege los registros y saldos acumulados hasta ese mes.
4. Consulte **Ver el informe archivado** y haga un [respaldo](respaldo.md).

Para corregir un mes cerrado, abra su cierre y toque **Reabrir**. Si hay cierres posteriores, reábralos primero, comenzando por el más reciente. Documente cada motivo. Corrija, vuelva a revisar los meses afectados y ciérrelos en orden cronológico. Consulte **Historial de este mes** para ver cierres y reaperturas.

## Elegir y entregar un informe

<img src="../images/pantallas/5-informe-mensual.png" width="260" alt="Vista previa del informe mensual y sus firmas">

| En **Informes** | Para qué sirve |
|---|---|
| **Informe mensual** | Presentar las cuentas a la junta. |
| **Movimientos del mes** | Revisar ingresos, egresos y traslados. |
| **Balance por departamento** | Consultar el saldo de cada fondo. |
| **Resumen anual** y **Análisis y gráficos** | Revisar los resultados del año activo. |
| **Libro completo en Excel** | Exportar el año activo a un archivo XLSX. |

En la vista previa de los informes con firmas, revise los nombres de tesorero y primer anciano. Puede agregar Mayordomía o diácono. Si falta un nombre, complete **Iglesia → Editar**. Use **Guardar** para conservar el PDF o **Compartir PDF** para enviarlo.

Para entregar un resumen individual, abra **Informes → Estado de aportes → Preparar estado**. Busque a la persona por nombre o código y elija los meses **Desde** y **Hasta**. En **Verifique el destinatario**, compruebe el nombre, el código, el período y el total. Con **Ver detalle** puede revisar cada aporte. Si todo es correcto, toque **Es para** y el nombre. Los sobres sin nombre o código quedan fuera. Si faltan aportes, compruebe que los sobres de la persona tengan el mismo código.
