import 'package:flutter/material.dart';

import '../almacen.dart';
import '../avisos_android.dart';
import '../bloqueo.dart';
import '../idioma.dart';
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
      appBar: AppBar(title: Text(tr('Aplicación'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          Titulo(tr('Idioma')),
          Card(
            clipBehavior: Clip.antiAlias,
            child: RadioGroup<Idioma>(
              groupValue: idioma,
              onChanged: (nuevo) async {
                if (nuevo == null || nuevo == idioma) return;
                try {
                  await tema.elegirIdioma(nuevo);
                } catch (_) {
                  if (context.mounted) {
                    aviso(
                      context,
                      tr('El idioma se aplicó, pero no se pudo guardar en el dispositivo.'),
                    );
                  }
                }
                // Los avisos ya programados llevan el texto del idioma anterior.
                if (almacen.listo) avisosAndroid.actualizar();
              },
              child: Column(
                children: [
                  for (final i in Idioma.values)
                    RadioListTile<Idioma>(
                      value: i,
                      title: Text(i.nombre),
                    ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
            child: Text(
              tr(
                'Cambia las pantallas, los informes en PDF y el Excel. '
                'Lo que usted escribió en el libro queda igual.',
              ),
            ),
          ),
          Titulo(tr('Apariencia')),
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
                    aviso(context, tr('El tema se aplicó, pero no se pudo guardar en el dispositivo.'));
                  }
                }
              },
              child: Column(
                children: [
                  RadioListTile<ThemeMode>(
                    value: ThemeMode.system,
                    title: Text(tr('Sistema')),
                    subtitle: Text(
                      tr('Sigue el modo del dispositivo (ahora {0})', [oscuro ? tr('oscuro') : tr('claro')]),
                    ),
                    secondary: const Icono(Iconos.sistema),
                  ),
                  RadioListTile<ThemeMode>(
                    value: ThemeMode.light,
                    title: Text(tr('Claro')),
                    secondary: const Icono(Iconos.claro),
                  ),
                  RadioListTile<ThemeMode>(
                    value: ThemeMode.dark,
                    title: Text(tr('Oscuro')),
                    secondary: const Icono(Iconos.oscuro),
                  ),
                ],
              ),
            ),
          ),
          Titulo(tr('Letra')),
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
                    aviso(context, tr('La letra se aplicó, pero no se pudo guardar en el dispositivo.'));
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
                        tr('Diezmo y ofrenda 12,345.67'),
                        style: TextStyle(fontFamily: f),
                      ),
                    ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
            child: Text(tr('Los informes en PDF usan siempre Archivo.')),
          ),
          if (almacen.listo && almacen.autorizado) ...[
            Titulo(tr('Seguridad')),
            Card(
              child: ListenableBuilder(
                listenable: bloqueo,
                builder: (context, _) => SwitchListTile(
                  secondary: const Icono(Iconos.huella),
                  title: Text(tr('Huella o PIN al abrir')),
                  subtitle: Text(
                    tr('Usa el bloqueo de este teléfono. También se pide tras cinco minutos fuera de la app.'),
                  ),
                  value: bloqueo.activo,
                  onChanged: (v) async {
                    try {
                      final hecho = await bloqueo.cambiar(v);
                      final error = bloqueo.error;
                      if (!hecho && error != null && context.mounted) aviso(context, error);
                    } catch (_) {
                      if (context.mounted) aviso(context, tr('No se pudo guardar la preferencia.'));
                    }
                  },
                ),
              ),
            ),
            Titulo(tr('Avisos')),
            Card(
              child: ListTile(
                leading: const Icono(Iconos.avisos),
                title: Text(tr('Avisos de la agenda')),
                subtitle: Text(tr('Pagos y tareas próximas, sonido y horario de silencio')),
                trailing: const Icono(Iconos.siguiente),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(builder: (_) => const PreferenciasAgenda()),
                ),
              ),
            ),
          ],
          Titulo(tr('Acerca de')),
          Grupo([
            Renglon(
              tr('Versión y licencias'),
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
