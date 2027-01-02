import 'package:flutter/material.dart';

import '../almacen.dart';
import '../animaciones.dart';
import '../formato.dart';
import '../idioma.dart';
import '../permisos.dart';
import 'agenda.dart';
import 'comunes.dart';
import 'conteo.dart';
import 'formularios.dart';
import 'gestion_local.dart';
import 'iconos.dart';
import 'navegacion.dart';

/// Inicio, Libro, Registrar, Informes e Iglesia. Abajo en el teléfono; al costado en la tablet.
class BarraPrincipal extends StatelessWidget {
  const BarraPrincipal({super.key, this.lateral = false});
  final bool lateral;
  static const ancho = 88.0;

  // Escucha por su cuenta: se usa como «const» y nadie más la redibuja.
  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: navegacion, builder: (context, _) => _barra(context));

  Widget _barra(BuildContext context) {
    final tema = Theme.of(context);
    final m = Marca.de(context);
    final registra = almacen.puede(Permiso.registrar);
    Widget boton(int pagina, Dibujo icono, String texto) {
      final activa = navegacion.pagina == pagina;
      final color = activa ? tema.colorScheme.onSurface : m.suave;
      final contenido = Semantics(
        button: true,
        selected: activa,
        child: InkWell(
          onTap: () => navegacion.ir(pagina),
          child: Padding(
            padding: EdgeInsets.only(top: lateral ? 12 : 8, bottom: lateral ? 10 : 6),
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
                Caja(
                  ancho: activa ? 18 : 0,
                  alto: 3,
                  color: activa ? color : color.withValues(alpha: 0),
                  radio: 2,
                ),
              ],
            ),
          ),
        ),
      );
      return lateral ? contenido : Expanded(child: contenido);
    }

    final agregar = Tooltip(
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
    );
    final inicio = boton(Navegacion.inicio, Iconos.tablero, tr('Inicio'));
    final libro = boton(Navegacion.libro, Iconos.movimientos, tr('Libro'));
    final informes = boton(Navegacion.informes, Iconos.informes, tr('Informes'));
    final iglesia = boton(Navegacion.iglesia, Iconos.iglesia, tr('Iglesia'));

    if (lateral) {
      return Material(
        color: tema.cardTheme.color,
        child: Container(
          decoration: BoxDecoration(
            border: Border(right: BorderSide(color: m.linea)),
          ),
          height: double.infinity,
          child: SafeArea(
            right: false,
            child: SizedBox(
              width: ancho,
              // En un teléfono acostado la barra puede ser más alta que la pantalla.
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (registra) ...[Center(child: agregar), const SizedBox(height: 12)],
                    inicio,
                    libro,
                    informes,
                    iglesia,
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }
    return Material(
      color: tema.cardTheme.color,
      child: Container(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: m.linea)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(children: [inicio, libro, if (registra) agregar, informes, iglesia]),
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
                      Text(
                        tr('¿Qué va a registrar?'),
                        style: Theme.of(hoja).textTheme.headlineSmall,
                      ),
                      Text(
                        fechaLarga(fechaPorDefecto()),
                        style: Theme.of(hoja).textTheme.bodySmall,
                      ),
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
