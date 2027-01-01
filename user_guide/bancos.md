# Conciliación bancaria

[Guía de usuario](README.md) · [Continuar con el cierre](cierre.md)

Tenga a mano el estado de cuenta del mes. Repita el proceso para cada banco.

1. Abra **Libro → Cuentas → Conciliar**. Verifique el mes y seleccione **Cuenta**.
2. Toque **Anotar saldo del estado de cuenta**. Escriba el saldo final según el banco. Use **Ajustes (+/-)** solo si conoce la causa y el signo del ajuste. Toque **Guardar**.
3. Marque las operaciones que aparecen en el estado, a mano o mediante un CSV.
4. Compare **Saldo conciliado** con **Según el libro**. Busque **Conciliado** antes de pasar a otra cuenta.

## Marcar a mano

En **Partidas en tránsito**, toque cada operación que aparezca en el estado y anote la fecha en que el banco la registró. Deje pendientes las que aún no aparecen. Si marcó una por error, búsquela en **Partidas marcadas del libro**, quite la fecha bancaria con **Desmarcar** y vuelva a marcarla si corresponde.

## Importar el estado de cuenta

1. Descargue el estado en CSV. Si el banco entrega Excel, guarde una copia en formato CSV.
2. Toque **Importar estado de cuenta (CSV)** y elija el archivo.
3. Revise **Columnas del archivo**. Identifique fecha y monto, o fecha, débito y crédito. Compruebe las filas que la app no pudo leer.
4. Verifique las **Coincidencias claras**, que vienen marcadas. En **Por revisar**, compare fechas, referencias e importes, especialmente si hay pagos iguales.
5. Revise **En el banco, sin registro en la app**. La importación no crea esos movimientos. Compruebe si faltan comisiones o intereses y regístrelos en el libro. Si el impuesto aparece por separado, revise primero si el gasto ya lo incluye.
6. Toque **Conciliar … seleccionados** para aplicar las marcas. Puede volver a importar el archivo sin repetir las partidas ya conciliadas.

## Si aparece «No coincide»

Compruebe el saldo final, el mes, la cuenta y las fechas bancarias. Revise depósitos pendientes de acreditación y pagos que el banco aún no ha descontado.

**Ejemplo.** El estado termina en RD$ 10,000. El libro incluye un depósito de RD$ 1,200 y un cheque de RD$ 500 que aún no aparecen en el banco. Sin otros ajustes, el saldo conciliado es RD$ 10,000 + RD$ 1,200 − RD$ 500 = RD$ 10,700. Compare ese resultado con el libro.

Use **Informe en PDF** para conservar el detalle de la conciliación.
