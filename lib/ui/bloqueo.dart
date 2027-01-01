import 'package:flutter/material.dart';

import '../bloqueo.dart';
import '../idioma.dart';
import '../plataforma.dart';
import 'iconos.dart';

/// Va por encima de MaterialApp: recibe antes que él los avisos del sistema.
class GuardiaBloqueo extends StatefulWidget {
  const GuardiaBloqueo({super.key, required this.child});
  final Widget child;
  @override
  State<GuardiaBloqueo> createState() => _GuardiaBloqueoState();
}

class _GuardiaBloqueoState extends State<GuardiaBloqueo> with WidgetsBindingObserver {
  late final AppLifecycleListener _ciclo;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ciclo = AppLifecycleListener(onHide: bloqueo.ocultar, onShow: bloqueo.mostrar);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ciclo.dispose();
    super.dispose();
  }

  // Con la app bloqueada, «atrás» no debe cerrar la pantalla que está debajo.
  @override
  Future<bool> didPopRoute() async => bloqueo.bloqueado;

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Oculta la app sin destruirla: al desbloquear, un formulario a medias sigue igual.
Widget conBloqueo(BuildContext context, Widget? child) => ListenableBuilder(
  listenable: bloqueo,
  builder: (context, _) => Stack(
    children: [
      ExcludeFocus(
        excluding: bloqueo.bloqueado,
        child: Offstage(offstage: bloqueo.bloqueado, child: child),
      ),
      if (bloqueo.bloqueado) const Positioned.fill(child: PantallaBloqueo()),
    ],
  ),
);

class PantallaBloqueo extends StatefulWidget {
  const PantallaBloqueo({super.key});
  @override
  State<PantallaBloqueo> createState() => _PantallaBloqueoState();
}

class _PantallaBloqueoState extends State<PantallaBloqueo> {
  late final AppLifecycleListener _ciclo;
  bool _pedido = false;

  @override
  void initState() {
    super.initState();
    _ciclo = AppLifecycleListener(onResume: _pedirUnaVez);
    final estado = WidgetsBinding.instance.lifecycleState;
    if (estado == null || estado == AppLifecycleState.resumed) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _pedirUnaVez());
    }
  }

  // Cancelar el diálogo también reanuda la app: sin esto, volvería a salir sin fin.
  void _pedirUnaVez() {
    if (_pedido) return;
    _pedido = true;
    bloqueo.abrir();
  }

  @override
  void dispose() {
    _ciclo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final error = bloqueo.error;
    // Material y no Scaffold: así los avisos de la app no aparecen sobre el bloqueo.
    return Material(
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                Icono(Iconos.candado, tamano: 48, color: Theme.of(context).colorScheme.primary),
                const SizedBox(height: 16),
                Text(tr('Tesorería bloqueada'), style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                Text(
                  error ??
                      (esIOS
                          ? tr('Use Face ID, Touch ID o el código de este dispositivo.')
                          : tr('Use la huella o el PIN de este dispositivo.')),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: bloqueo.abrir,
                  icon: const Icono(Iconos.huella),
                  label: Text(tr('Desbloquear')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
