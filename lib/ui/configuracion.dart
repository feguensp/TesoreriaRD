import 'dart:math';

import 'package:flutter/material.dart';

import '../almacen.dart';
import '../avisos.dart';
import '../bloqueo.dart';
import '../datos_app.dart';
import '../formato.dart';
import '../idioma.dart';
import '../plataforma.dart';
import '../tema.dart';
import 'adaptable.dart';
import 'agenda.dart';
import 'comunes.dart';
import 'iconos.dart';

class PantallaConfiguracion extends StatelessWidget {
  const PantallaConfiguracion({super.key});

  @override
  Widget build(BuildContext context) {
    final tema = TemaActual.de(context);
    final oscuro = MediaQuery.platformBrightnessOf(context) == Brightness.dark;
    return Scaffold(
      appBar: AppBar(title: Text(tr('Aplicación'))),
      body: ListView(
        padding: margen(context, arriba: 0),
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
                if (almacen.listo) avisos.actualizar();
              },
              child: Column(
                children: [
                  for (final i in Idioma.values)
                    RadioListTile<Idioma>(value: i, title: Text(i.nombre)),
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
                    aviso(
                      context,
                      tr('El tema se aplicó, pero no se pudo guardar en el dispositivo.'),
                    );
                  }
                }
              },
              child: Column(
                children: [
                  RadioListTile<ThemeMode>(
                    value: ThemeMode.system,
                    title: Text(tr('Sistema')),
                    subtitle: Text(
                      tr('Sigue el modo del dispositivo (ahora {0})', [
                        oscuro ? tr('oscuro') : tr('claro'),
                      ]),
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
          Titulo(tr('Tamaño')),
          const _Tamano(),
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
                    aviso(
                      context,
                      tr('La letra se aplicó, pero no se pudo guardar en el dispositivo.'),
                    );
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
          Titulo(tr('Animaciones')),
          Card(
            clipBehavior: Clip.antiAlias,
            child: SwitchListTile(
              title: Text(tr('Animaciones suaves')),
              subtitle: Text(
                // Android manda: con sus animaciones quitadas, la app tampoco las muestra.
                MediaQuery.disableAnimationsOf(context)
                    ? tr('Este dispositivo tiene las animaciones desactivadas en sus ajustes.')
                    : tr('Suaviza los cambios de pantalla y de vista. Desactívelas si prefiere cambios inmediatos.'),
              ),
              value: tema.animaciones,
              onChanged: (v) async {
                try {
                  await tema.elegirAnimaciones(v);
                } catch (_) {
                  if (context.mounted) aviso(context, tr('No se pudo guardar la preferencia.'));
                }
              },
            ),
          ),
          if (almacen.listo && almacen.autorizado) ...[
            Titulo(tr('Seguridad')),
            Card(
              child: ListenableBuilder(
                listenable: bloqueo,
                builder: (context, _) => SwitchListTile(
                  secondary: const Icono(Iconos.huella),
                  title: Text(
                    esIOS ? tr('Face ID, Touch ID o código al abrir') : tr('Huella o PIN al abrir'),
                  ),
                  subtitle: Text(
                    tr(
                      'Usa el bloqueo de este dispositivo. También se pide tras cinco minutos fuera de la app.',
                    ),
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
                applicationName: nombreApp,
                applicationVersion: versionApp,
              ),
            ),
          ]),
        ],
      ),
    );
  }
}

/// Agranda o reduce toda la interfaz de diez en diez por ciento.
class _Tamano extends StatelessWidget {
  const _Tamano();

  @override
  Widget build(BuildContext context) {
    final tema = TemaActual.de(context);
    final textos = Theme.of(context).textTheme;
    final maximo = escalaMaximaDe(context);
    // Si la pantalla no admite el tamaño guardado, se muestra el que se usa.
    final actual = min(tema.escala, maximo);

    Future<void> elegir(int nueva) async {
      try {
        await tema.elegirEscala(nueva);
      } catch (_) {
        if (context.mounted) {
          aviso(context, tr('El tamaño se aplicó, pero no se pudo guardar en el dispositivo.'));
        }
      }
    }

    Widget boton(String texto, Dibujo icono, int nueva) => IconButton.outlined(
      tooltip: texto,
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      onPressed: nueva < escalas.first || nueva > maximo ? null : () => elegir(nueva),
      icon: Icono(icono),
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                boton(tr('Reducir'), Iconos.menos, actual - 10),
                Expanded(
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      pct(actual / 100),
                      textAlign: TextAlign.center,
                      style: textos.headlineSmall,
                    ),
                  ),
                ),
                boton(tr('Aumentar'), Iconos.agregar, actual + 10),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              tr(
                'Cambia la letra, los iconos, los botones y los espacios. En esta pantalla llega hasta {0}.',
                [pct(maximo / 100)],
              ),
              style: textos.bodySmall,
            ),
            if (actual != 100)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton(
                  onPressed: () => elegir(100),
                  child: Text(tr('Volver al tamaño normal')),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
