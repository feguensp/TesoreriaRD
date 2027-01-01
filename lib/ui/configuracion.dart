import 'package:flutter/material.dart';

import '../almacen.dart';
import '../bloqueo.dart';
import '../tema.dart';
import 'agenda.dart';
import 'comunes.dart';

class PantallaConfiguracion extends StatelessWidget {
  const PantallaConfiguracion({super.key});

  @override
  Widget build(BuildContext context) {
    final tema = TemaActual.de(context);
    final oscuro = MediaQuery.platformBrightnessOf(context) == Brightness.dark;
    final estilo = Theme.of(context).textTheme.titleMedium;
    return Scaffold(
      appBar: AppBar(title: const Text('Ajustes')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Apariencia', style: estilo),
          const SizedBox(height: 8),
          Card(
            clipBehavior: Clip.antiAlias,
            child: RadioGroup<ThemeMode>(
              groupValue: tema.value,
              onChanged: (modo) async {
                if (modo == null || modo == tema.value) return;
                try {
                  await tema.elegir(modo);
                } catch (_) {
                  if (context.mounted) {
                    aviso(context, 'El tema se aplicó, pero no se pudo guardar en el dispositivo.');
                  }
                }
              },
              child: Column(
                children: [
                  RadioListTile<ThemeMode>(
                    value: ThemeMode.system,
                    title: const Text('Sistema'),
                    subtitle: Text(
                      'Sigue el modo del dispositivo (ahora ${oscuro ? "oscuro" : "claro"})',
                    ),
                    secondary: const Icon(Icons.brightness_auto_outlined),
                  ),
                  const RadioListTile<ThemeMode>(
                    value: ThemeMode.light,
                    title: Text('Claro'),
                    secondary: Icon(Icons.light_mode_outlined),
                  ),
                  const RadioListTile<ThemeMode>(
                    value: ThemeMode.dark,
                    title: Text('Oscuro'),
                    secondary: Icon(Icons.dark_mode_outlined),
                  ),
                ],
              ),
            ),
          ),
          if (almacen.listo && almacen.autorizado) ...[
            const SizedBox(height: 20),
            Text('Seguridad', style: estilo),
            Card(
              child: ListenableBuilder(
                listenable: bloqueo,
                builder: (context, _) => SwitchListTile(
                  secondary: const Icon(Icons.fingerprint),
                  title: const Text('Huella o PIN al abrir'),
                  subtitle: const Text(
                    'Usa el bloqueo de este teléfono. También se pide tras cinco minutos fuera de la app.',
                  ),
                  value: bloqueo.activo,
                  onChanged: (v) async {
                    try {
                      final hecho = await bloqueo.cambiar(v);
                      final error = bloqueo.error;
                      if (!hecho && error != null && context.mounted) aviso(context, error);
                    } catch (_) {
                      if (context.mounted) aviso(context, 'No se pudo guardar la preferencia.');
                    }
                  },
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text('Agenda', style: estilo),
            Card(
              child: ListTile(
                leading: const Icon(Icons.notifications_outlined),
                title: const Text('Notificaciones'),
                subtitle: const Text('Avisos, sonido y horario de silencio'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(builder: (_) => const PreferenciasAgenda()),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
