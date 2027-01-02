# Plan de trabajo de Tesorería RD

Revisión estática del código en `9c15e5c`. El [roadmap](ROADMAP.md) ordena las entregas. Cada fila define una prueba de aceptación. El roadmap distingue la cobertura local de la verificación pendiente en campo. Las rutas parten de `lib/`.

## Cómo se usará en la iglesia

En 2023 la [División Interamericana](https://interamerica.org/es/2023/02/lideres-adventistas-de-interamerica-examinan-el-sistema-financiero-en-busca-de-un-mayor-impacto-misionero/) informó que las iglesias de la Unión Dominicana usaban Ecclesia 7 para actualizar los sobres semanales y describió su función en las remesas. El [Manual de la Iglesia, edición 2022](https://secretariat.adventist.org/wp-content/uploads/2023/12/MANUAL_DE_LA_IGLESIA_2022.pdf#page=163) explica el envío del diezmo a la Asociación. Como referencia de diseño, [Planning Center Giving](https://www.planningcenter.com/blog/faster-flexible-batches) agrupa aportes en efectivo y cheques por lote.

Proponemos que la tesorería trabaje sin conexión, cuadre cada sábado y coteje el resultado con el sistema que use su campo. Antes del piloto, pedir al tesorero local y a la Asociación un sobre, una relación de remesa y un cierre anonimizados. Confirmar el sistema vigente, códigos, distribución, redondeo, plazos, autorizaciones y tratamiento de comisiones e impuestos. Documentar quién validó cada regla y desde cuándo aplica.

En `modelos.dart`, la ofrenda ordinaria comienza con 20 % para campo y 20 % mundial. La radio lleva 3 % en la Asociación Central Dominicana y 0 % en los demás campos. Queda local el 57 % o el 60 %. Son valores iniciales de la app. Validarlos antes de usarlos en una iglesia.

## Diez mejoras de funciones actuales

| ID | Hallazgo en el código | Cambio y prueba de aceptación |
| --- | --- | --- |
| M01 | `almacen.dart`, `_escribir` captura el error y el formulario puede ofrecer el recibo como guardado. | Propagar el fallo y permitir reintentar. Simular disco lleno, comprobar que no se emite recibo y que al reintentar queda un solo ingreso tras reiniciar. |
| M02 | `ui/formularios.dart` edita una línea y agrupa el PDF por número, fecha y aportante (E5). | Dar identidad al sobre y editarlo completo. Cambiar la fecha de un sobre de dos líneas y verificar ambos conceptos en un PDF. Separar dos sobres anónimos coincidentes y revisar agrupaciones antiguas ambiguas. |
| M03 | `ui/ajustes.dart`, `_enUso` omite el saldo inicial y los extractos de la cuenta (E6). | Bloquear la eliminación en ambos casos. Probar una cuenta con RD$500 iniciales y otra con solo extracto. El cuadre debe conservarse. |
| M04 | `ui/conciliacion.dart` marca partidas pendientes y no permite revertir una heredada que ya salió de la lista (E4). | Mostrar las marcadas y permitir quitar la fecha en períodos abiertos. Revertir un cheque de diciembre marcado en enero y comprobar que reaparece una sola vez. |
| M05 | `contabilidad.dart`, `reparto` redondea tres destinos por separado. Con un centavo y dos destinos al 50 % puede quedar −1 local. | Aplicar el método de reparto de centavos validado por el campo. Probar importes de 1 a 100 centavos. Ninguna parte negativa y suma exacta. |
| M06 | `reparto` e `impuestoDe` consultan el concepto y la tasa actuales al recalcular el libro. | Conservar la regla aplicada a cada operación. Cambiar tasas en marzo y verificar que el informe de febrero mantiene importes y destinos. |
| M07 | `reparto` atribuye todo a la iglesia si falta el concepto y `deptoDeIngreso` puede perder el destino. | Identificar referencias rotas antes de aceptar un libro. Una ofrenda protemplo con departamento inexistente debe indicar la línea afectada y bloquear el cierre. |
| M08 | `almacen.dart`, `restaurar` sustituye los datos en memoria antes de confirmar la escritura. | Validar en una copia temporal y activar solo tras guardar. Interrumpir la restauración y comprobar que siguen disponibles el libro anterior y sus saldos al reiniciar. |
| M09 | `bytesRespaldo` exporta JSON legible con información de aportantes. | Ofrecer respaldo cifrado por defecto y mantener la lectura de v1. Probar recuperación en otro teléfono, clave incorrecta sin reemplazo y ausencia de nombres legibles en el archivo protegido. |
| M10 | `ui/ajustes.dart` permite volver a trasladar saldos desde el año anterior con una confirmación general. | Mostrar diferencias por cuenta, departamento, tránsito y remesa antes de aplicar. Cancelar sin cambios y repetir la actualización sin duplicar partidas. |

## Diez funciones nuevas

Implementación local en `gestion.dart` y `ui/gestion_local.dart`. Consulte la [guía de usuario](../user_guide/README.md) para conocer el alcance y las restricciones.

| ID | Función propuesta | Prueba de aceptación |
| --- | --- | --- |
| N01 | Lote de sábado con doble revisión. Vincular el conteo existente a sobres y ofrenda suelta por culto. | Dos cultos del mismo día cuadran por separado. Una diferencia por medio de pago impide confirmar el lote hasta corregirla y registrar dos responsables distintos. |
| N02 | Seguimiento del depósito de cada lote. | Vincular dos depósitos parciales a un lote, mostrar el efectivo pendiente y excluir transferencias ya recibidas en banco. El depósito no aumenta los ingresos. |
| N03 | Hoja de cotejo para Ecclesia 7 o el sistema confirmado por el campo. | Comparar por semana y código los totales locales con los reportados, localizar una diferencia de RD$1 y exportar el detalle sin nombres. Sin depender de una API. |
| N04 | Expediente de remesa por período con comprobante y acuse del campo. | Aplicar un pago parcial a diciembre en enero, conservar el saldo pendiente y distinguir lo enviado de lo confirmado sin duplicar el egreso. |
| N05 | Perfiles locales para conteo, tesorería y revisión. | El auxiliar registra su lote sin ver aportes históricos. El revisor consulta informes sin editar y solo tesorería autorizada exporta datos personales. |
| N06 | Bitácora y anulaciones con motivo. | Al anular un egreso se conserva el original, usuario, fecha y motivo. El saldo se corrige una vez y la bitácora sobrevive a la restauración. |
| N07 | Cierre mensual con reapertura controlada. | Bloquear cambios al mes informado, incluso desde ajustes y arrastres. Una reapertura autorizada registra el motivo y conserva el informe previo y su revisión. |
| N08 | Presupuesto aprobado por la junta y seguimiento por departamento. | Comparar presupuesto, ejecución y saldo disponible por separado. Una ofrenda designada para construcción no aumenta el presupuesto de jóvenes. |
| N09 | Solicitudes de gasto con referencia al acta y soporte adjunto. | Una solicitud rechazada no mueve caja. Una aprobada genera un único egreso vinculado al acuerdo y al comprobante recuperable desde el respaldo. |
| N10 | Estado individual de aportes por período. | Consolidar varios recibos del mismo aportante, excluir anulaciones y aportes anónimos, separar homónimos por identificador y revisar el destinatario antes de compartir. |

## Ensayo de un sábado y su cierre

Usar datos ficticios y saldos iniciales en cero. Registrar RD$1,000 de diezmo en efectivo, RD$500 de ofrenda ordinaria en efectivo y RD$200 por transferencia para construcción. El conteo debe mostrar RD$1,500 físicos y RD$1,700 en total. Depositar el efectivo en dos partes de RD$900 y RD$600. Tras el primer depósito quedan RD$600 en caja.

Con los valores de la Asociación Central Dominicana, el campo recibe RD$1,100, mundial RD$100 y radio RD$15. La remesa suma RD$1,215 y quedan RD$485 locales, incluidos RD$200 para construcción. Simular un pago exento de RD$1,000. Deben quedar RD$700 en banco, RD$215 por remitir y RD$485 locales. Restaurar en otro dispositivo y repetir el cotejo. Si el campo confirma otras reglas, crear un segundo caso con sus resultados esperados.

## Agenda y operaciones previstas

Los [criterios N11 a N20](ROADMAP.md#fase-6--agenda-y-movimientos-programados) se prueban con estos recorridos.

1. Descargar el estado de enero, adjuntar el comprobante y completar solo enero. Febrero permanece pendiente.
2. Programar el informe cada tres meses, posponer una presentación y verificar que se conserva el calendario siguiente.
3. Confirmar un pago de internet y comprobar que se carga una vez, incluido el impuesto si procede. Vincular el siguiente pago a un egreso manual.
4. Comparar el saldo real antes y después de programar aportes. Únicamente la confirmación cambia la contabilidad.
5. Restaurar la agenda, revisar el historial y validar los avisos privados en un teléfono con permiso y sin él.
