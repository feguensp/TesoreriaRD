import 'package:flutter/material.dart';

import '../almacen.dart';
import '../bloqueo.dart';
import '../tema.dart';
import 'agenda.dart';
import 'comunes.dart';
import 'iconos.dart';

/// Igual que en pubspec.yaml; lo comprueba una prueba.
const versionApp = '1.0.0';

class PantallaConfiguracion extends StatelessWidget {
  const PantallaConfiguracion({super.key});

  @override
  Widget build(BuildContext context) {
    final tema = TemaActual.de(context);
    final oscuro = MediaQuery.platformBrightnessOf(context) == Brightness.dark;
    return Scaffold(
      appBar: AppBar(title: const Text('Aplicación')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          const Titulo('Apariencia'),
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
                    secondary: const Icono(Iconos.sistema),
                  ),
                  const RadioListTile<ThemeMode>(
                    value: ThemeMode.light,
                    title: Text('Claro'),
                    secondary: Icono(Iconos.claro),
                  ),
                  const RadioListTile<ThemeMode>(
                    value: ThemeMode.dark,
                    title: Text('Oscuro'),
                    secondary: Icono(Iconos.oscuro),
                  ),
                ],
              ),
            ),
          ),
          const Titulo('Letra'),
          Card(
            clipBehavior: Clip.antiAlias,
            child: RadioGroup<String>(
              groupValue: tema.fuente,
              onChanged: (nombre) async {
                if (nombre == null || nombre == tema.fuente) return;
                try {
                  await tema.elegirFuente(nombre);
                } catch (_) {
                  if (context.mounted) {
                    aviso(context, 'La letra se aplicó, pero no se pudo guardar en el dispositivo.');
                  }
                }
              },
              child: Column(
                children: [
                  for (final f in fuentes)
                    RadioListTile<String>(
                      value: f,
                      title: Text(f, style: TextStyle(fontFamily: f)),
                      subtitle: Text(
                        'Diezmo y ofrenda 12,345.67',
                        style: TextStyle(fontFamily: f),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(4, 8, 4, 0),
            child: Text('Los informes en PDF usan siempre Archivo.'),
          ),
          if (almacen.listo && almacen.autorizado) ...[
            const Titulo('Seguridad'),
            Card(
              child: ListenableBuilder(
                listenable: bloqueo,
                builder: (context, _) => SwitchListTile(
                  secondary: const Icono(Iconos.huella),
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
            const Titulo('Avisos'),
            Card(
              child: ListTile(
                leading: const Icono(Iconos.avisos),
                title: const Text('Avisos de la agenda'),
                subtitle: const Text('Pagos y tareas próximas, sonido y horario de silencio'),
                trailing: const Icono(Iconos.siguiente),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(builder: (_) => const PreferenciasAgenda()),
                ),
              ),
            ),
          ],
          const Titulo('Acerca de'),
          Grupo([
            Renglon(
              'Versión y licencias',
              icono: Iconos.informacion,
              nota: versionApp,
              alTocar: () => showLicensePage(
                context: context,
                applicationName: 'Tesorería ACD',
                applicationVersion: versionApp,
              ),
            ),
          ]),
        ],
      ),
    );
  }
}
