import 'package:flutter/material.dart';

import '../formato.dart';
import '../idioma.dart';
import 'agenda.dart';
import 'comunes.dart';
import 'conteo.dart';
import 'formularios.dart';
import 'gestion_local.dart';
import 'iconos.dart';
import 'navegacion.dart';

/// Inicio, Libro, Registrar, Informes e Iglesia.
class BarraPrincipal extends StatelessWidget {
  const BarraPrincipal({super.key});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final m = Marca.de(context);
    Widget boton(int pagina, Dibujo icono, String texto) {
      final activa = navegacion.pagina == pagina;
      final color = activa ? tema.colorScheme.onSurface : m.suave;
      return Expanded(
        child: Semantics(
          button: true,
          selected: activa,
          child: InkWell(
            onTap: () => navegacion.ir(pagina),
            child: Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 6),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icono(icono, color: color),
                  const SizedBox(height: 3),
                  Text(
                    texto,
                    maxLines: 1,
                    textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2),
                    style: tema.textTheme.labelMedium?.copyWith(
                      color: color,
                      fontWeight: activa ? FontWeight.w600 : null,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    width: 18,
                    height: 3,
                    decoration: BoxDecoration(
                      color: activa ? color : Colors.transparent,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Material(
      color: tema.cardTheme.color,
      child: Container(
        decoration: BoxDecoration(border: Border(top: BorderSide(color: m.linea))),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              children: [
                boton(Navegacion.inicio, Iconos.tablero, tr('Inicio')),
                boton(Navegacion.libro, Iconos.movimientos, tr('Libro')),
                Tooltip(
                  message: tr('Registrar'),
                  child: Material(
                    color: tema.colorScheme.primary,
                    borderRadius: BorderRadius.circular(16),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => registrar(context),
                      child: SizedBox(
                        width: 58,
                        height: 52,
                        child: Icono(Iconos.agregar, tamano: 28, color: tema.colorScheme.onPrimary),
                      ),
                    ),
                  ),
                ),
                boton(Navegacion.informes, Iconos.informes, tr('Informes')),
                boton(Navegacion.iglesia, Iconos.iglesia, tr('Iglesia')),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> registrar(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (hoja) {
    // La hoja se cierra antes: «atrás» desde el formulario vuelve a la página.
    void ir(Widget pantalla) {
      Navigator.pop(hoja);
      abrir(context, pantalla);
    }

    Widget opcion(Dibujo icono, String titulo, VoidCallback alTocar, [String? nota]) =>
        Renglon(titulo, icono: icono, nota: nota, alTocar: alTocar);

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const SizedBox(width: 4),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(tr('¿Qué va a registrar?'), style: Theme.of(hoja).textTheme.headlineSmall),
                      Text(fechaLarga(fechaPorDefecto()), style: Theme.of(hoja).textTheme.bodySmall),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: tr('Cerrar'),
                  icon: const Icono(Iconos.quitar),
                  onPressed: () => Navigator.pop(hoja),
                ),
              ],
            ),
            const SizedBox(height: 14),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Principal(
                    Iconos.recibo,
                    tr('Sobre'),
                    tr('Diezmo y ofrendas de una persona'),
                    () => ir(const FormIngreso()),
                  ),
                  const SizedBox(width: 10),
                  _Principal(
                    Iconos.egreso,
                    tr('Gasto'),
                    tr('Factura, pago o compra de la iglesia'),
                    () => ir(const FormEgreso()),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Grupo([
              opcion(
                Iconos.conteo,
                tr('Conteo del sábado'),
                () => ir(const FormConteo()),
                tr('Billetes, monedas y transferencias'),
              ),
            ]),
            Titulo(tr('Mover dinero')),
            Grupo([
              opcion(
                Iconos.banco,
                tr('Depositar en el banco'),
                () => irAlLibro(context, VistaLibro.cultos),
              ),
              opcion(
                Iconos.movimientos,
                tr('Pasar de una cuenta a otra'),
                () => ir(const FormTrasladoCuenta()),
              ),
              opcion(
                Iconos.departamentos,
                tr('Pasar de un departamento a otro'),
                () => ir(const FormTrasladoDepto()),
              ),
              opcion(
                Iconos.remesa,
                tr('Pagar la remesa al campo'),
                () => ir(const FormEgreso(remesa: true)),
              ),
            ]),
            Titulo(tr('Pedir y planificar')),
            Grupo([
              opcion(
                Iconos.presupuesto,
                tr('Solicitud de gasto para la junta'),
                () => ir(const GestionLocal(Seccion.solicitudes)),
              ),
              opcion(
                Iconos.agenda,
                tr('Tarea o pago programado'),
                () => ir(const PantallaAgenda()),
              ),
            ]),
          ],
        ),
      ),
    );
  },
);

class _Principal extends StatelessWidget {
  const _Principal(this.icono, this.titulo, this.nota, this.alTocar);
  final Dibujo icono;
  final String titulo;
  final String nota;
  final VoidCallback alTocar;
  @override
  Widget build(BuildContext context) {
    final textos = Theme.of(context).textTheme;
    return Expanded(
      child: Material(
        // Azul en los dos temas: es la acción más usada.
        color: Theme.of(context).brightness == Brightness.dark
            ? const Color(0xFF274464)
            : Marca.de(context).azul,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: alTocar,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icono(icono, tamano: 28, color: Colors.white),
                const SizedBox(height: 22),
                const Spacer(),
                Text(titulo, style: textos.titleLarge?.copyWith(fontSize: 19, color: Colors.white)),
                Text(nota, style: textos.bodySmall?.copyWith(color: suaveEnAzul)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
