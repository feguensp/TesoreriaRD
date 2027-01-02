import 'dart:math';

import 'package:flutter/material.dart';

import '../agenda.dart';
import '../almacen.dart';
import '../avisos.dart';
import '../bloqueo.dart';
import '../datos_app.dart';
import '../formato.dart';
import '../idioma.dart';
import '../permisos.dart';
import '../plataforma.dart';
import '../tema.dart';
import 'acerca.dart';
import 'adaptable.dart';
import 'agenda.dart';
import 'comunes.dart';
import 'iconos.dart';

/// Cada ajuste es una fila con su valor actual. Las opciones se abren en un panel.
class PantallaConfiguracion extends StatelessWidget {
  const PantallaConfiguracion({super.key});

  @override
  Widget build(BuildContext context) {
    final tema = TemaActual.de(context);
    return Scaffold(
      appBar: AppBar(title: Text(tr('Aplicación'))),
      body: ListView(
        padding: margen(context, arriba: 8),
        children: [
          Grupo([
            Renglon(
              tr('Idioma'),
              icono: Iconos.globo,
              nota: idioma.nombre,
              alTocar: () => _elegirIdioma(context),
            ),
            Renglon(
              tr('Tema'),
              icono: _tema(tema.value).$2,
              nota: _tema(tema.value).$1,
              alTocar: () => _elegirTema(context),
            ),
            Renglon(
              tr('Tamaño'),
              icono: Iconos.tamano,
              nota: pct(min(tema.escala, escalaMaximaDe(context)) / 100),
              alTocar: () => _panel<void>(context, tr('Tamaño'), (_) => const [_Tamano()]),
            ),
            Renglon(
              tr('Letra'),
              icono: Iconos.letra,
              nota: tema.fuente,
              alTocar: () => _elegirLetra(context),
            ),
            Renglon(
              tr('Animaciones'),
              icono: Iconos.rayo,
              nota: tema.animaciones && !MediaQuery.disableAnimationsOf(context)
                  ? tr('Activadas')
                  : tr('Desactivadas'),
              alTocar: () => _panel<void>(context, tr('Animaciones'), (_) => const [_Animaciones()]),
            ),
          ]),
          if (almacen.listo && almacen.puede(Permiso.registrar))
            ListenableBuilder(
              listenable: Listenable.merge([almacen, bloqueo]),
              builder: (context, _) => Grupo([
                if (almacen.puede(Permiso.administrar))
                  Renglon(
                    tr('Seguridad'),
                    icono: Iconos.huella,
                    nota: [
                      bloqueo.activo ? tr('Bloqueo activado') : tr('Bloqueo desactivado'),
                      // Sin bloqueo ni perfiles no hay acceso que volver a pedir.
                      if (bloqueo.activo || almacen.conPerfiles) textoEspera(bloqueo.minutos),
                    ].join('. '),
                    alTocar: () => _panel<void>(context, tr('Seguridad'), _seguridad),
                  ),
                Renglon(
                  tr('Avisos'),
                  icono: Iconos.avisos,
                  nota: almacen.datos.preferencias['activo'] == true
                      ? tr('Activados')
                      : tr('Desactivados'),
                  alTocar: () => abrir(context, const PreferenciasAgenda()),
                ),
              ]),
            ),
          Grupo([
            Renglon(
              tr('Acerca de'),
              icono: Iconos.informacion,
              nota: '$nombreApp $versionApp',
              alTocar: () => abrir(context, const PantallaAcerca()),
            ),
          ]),
        ],
      ),
    );
  }
}

(String, Dibujo) _tema(ThemeMode modo) => switch (modo) {
  ThemeMode.system => (tr('Sistema'), Iconos.sistema),
  ThemeMode.light => (tr('Claro'), Iconos.claro),
  ThemeMode.dark => (tr('Oscuro'), Iconos.oscuro),
};

/// Panel con las opciones de un ajuste. Se redibuja con el tema, así muestra el cambio al instante.
Future<T?> _panel<T>(
  BuildContext context,
  String titulo,
  List<Widget> Function(BuildContext) contenido,
) => showModalBottomSheet<T>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (hoja) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(titulo, style: Theme.of(hoja).textTheme.headlineSmall),
          const SizedBox(height: 12),
          ...contenido(hoja),
        ],
      ),
    ),
  ),
);

/// Opciones de un panel. Al elegir una, el panel se cierra y la devuelve.
Widget _opciones<T>(BuildContext hoja, T actual, List<RadioListTile<T>> opciones) => Card(
  clipBehavior: Clip.antiAlias,
  child: RadioGroup<T>(
    groupValue: actual,
    onChanged: (v) => Navigator.pop(hoja, v),
    child: Column(children: opciones),
  ),
);

Widget _nota(BuildContext hoja, String texto) => Padding(
  padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
  child: Text(texto, style: Theme.of(hoja).textTheme.bodySmall),
);

/// La preferencia se aplica aunque no se pueda guardar: en ese caso se avisa.
Future<void> _aplicar(BuildContext context, Future<void> Function() tarea, String fallo) async {
  try {
    await tarea();
  } catch (_) {
    if (context.mounted) _avisar(context, fallo);
  }
}

/// El aviso sale en la pantalla de debajo: un panel abierto lo taparía.
void _avisar(BuildContext context, String texto) {
  if (ModalRoute.of(context) is PopupRoute) Navigator.pop(context);
  aviso(context, texto);
}

Future<void> _elegirIdioma(BuildContext context) async {
  final tema = TemaActual.de(context);
  final nuevo = await _panel<Idioma>(
    context,
    tr('Idioma'),
    (hoja) => [
      _opciones(hoja, idioma, [
        for (final i in Idioma.values) RadioListTile(value: i, title: Text(i.nombre)),
      ]),
      _nota(
        hoja,
        tr(
          'Cambia las pantallas, los informes en PDF y el Excel. '
          'Lo que usted escribió en el libro queda igual.',
        ),
      ),
    ],
  );
  if (nuevo == null || nuevo == idioma || !context.mounted) return;
  await _aplicar(
    context,
    () => tema.elegirIdioma(nuevo),
    tr('El idioma se aplicó, pero no se pudo guardar en el dispositivo.'),
  );
  // Los avisos ya programados llevan el texto del idioma anterior.
  if (almacen.listo) avisos.actualizar();
}

Future<void> _elegirTema(BuildContext context) async {
  final tema = TemaActual.de(context);
  final modo = await _panel<ThemeMode>(context, tr('Tema'), (hoja) {
    final oscuro = MediaQuery.platformBrightnessOf(hoja) == Brightness.dark;
    return [
      _opciones(hoja, tema.value, [
        for (final modo in ThemeMode.values)
          RadioListTile(
            value: modo,
            title: Text(_tema(modo).$1),
            subtitle: modo != ThemeMode.system
                ? null
                : Text(
                    tr('Sigue el modo del dispositivo (ahora {0})', [
                      oscuro ? tr('oscuro') : tr('claro'),
                    ]),
                  ),
            secondary: Icono(_tema(modo).$2),
          ),
      ]),
    ];
  });
  if (modo == null || !context.mounted) return;
  await _aplicar(
    context,
    () => tema.elegir(modo),
    tr('El tema se aplicó, pero no se pudo guardar en el dispositivo.'),
  );
}

Future<void> _elegirLetra(BuildContext context) async {
  final tema = TemaActual.de(context);
  final nombre = await _panel<String>(
    context,
    tr('Letra'),
    (hoja) => [
      _opciones(hoja, tema.fuente, [
        for (final f in fuentes)
          RadioListTile(
            value: f,
            title: Text(f, style: TextStyle(fontFamily: f)),
            subtitle: Text(tr('Diezmo y ofrenda 12,345.67'), style: TextStyle(fontFamily: f)),
          ),
      ]),
      _nota(hoja, tr('Los informes en PDF usan siempre Archivo.')),
    ],
  );
  if (nombre == null || !context.mounted) return;
  await _aplicar(
    context,
    () => tema.elegirFuente(nombre),
    tr('La letra se aplicó, pero no se pudo guardar en el dispositivo.'),
  );
}

class _Animaciones extends StatelessWidget {
  const _Animaciones();

  @override
  Widget build(BuildContext context) {
    final tema = TemaActual.de(context);
    return Card(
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
        onChanged: (v) => _aplicar(
          context,
          () => tema.elegirAnimaciones(v),
          tr('No se pudo guardar la preferencia.'),
        ),
      ),
    );
  }
}

List<Widget> _seguridad(BuildContext hoja) => [
  Card(
    clipBehavior: Clip.antiAlias,
    child: ListenableBuilder(
      listenable: bloqueo,
      builder: (context, _) => Column(
        children: [
          SwitchListTile(
            secondary: const Icono(Iconos.huella),
            title: Text(
              esIOS ? tr('Face ID, Touch ID o código al abrir') : tr('Huella o PIN al abrir'),
            ),
            subtitle: Text(tr('Usa el bloqueo de este dispositivo.')),
            value: bloqueo.activo,
            onChanged: (v) => _aplicar(context, () async {
              final hecho = await bloqueo.cambiar(v);
              final error = bloqueo.error;
              if (!hecho && error != null && context.mounted) _avisar(context, error);
            }, tr('No se pudo guardar la preferencia.')),
          ),
          ListTile(
            leading: const Icono(Iconos.hora),
            title: Text(tr('Volver a pedir acceso')),
            subtitle: Text(textoEspera(bloqueo.minutos)),
            trailing: const Icono(Iconos.siguiente),
            onTap: () => _elegirEspera(context),
          ),
        ],
      ),
    ),
  ),
];

String textoEspera(int minutos) => switch (minutos) {
  0 => tr('Siempre, al salir de la app'),
  1 => tr('Tras 1 minuto fuera de la app'),
  60 => tr('Tras 1 hora fuera de la app'),
  < 60 => tr('Tras {0} minutos fuera de la app', [minutos]),
  _ => tr('Tras {0} horas fuera de la app', [minutos ~/ 60]),
};

/// El mismo tiempo vale para la huella y para el PIN del perfil.
Future<void> _elegirEspera(BuildContext context) async {
  final elegida = await _panel<int>(
    context,
    tr('Volver a pedir acceso'),
    (hoja) => [
      Grupo([
        Renglon(
          tr('Dispositivo personal'),
          icono: Iconos.persona,
          nota: textoEspera(Bloqueo.personal),
          alTocar: () => Navigator.pop(hoja, Bloqueo.personal),
        ),
        Renglon(
          tr('Dispositivo compartido'),
          icono: Iconos.perfiles,
          nota: textoEspera(Bloqueo.compartido),
          alTocar: () => Navigator.pop(hoja, Bloqueo.compartido),
        ),
      ]),
      const SizedBox(height: 4),
      _opciones(hoja, bloqueo.minutos, [
        for (final m in Bloqueo.esperas) RadioListTile(value: m, title: Text(textoEspera(m))),
      ]),
      _nota(
        hoja,
        tr('Vale para la huella y para el PIN de los perfiles. Si el sistema cierra la app, siempre se pide.'),
      ),
    ],
  );
  if (elegida == null || !context.mounted) return;
  await _aplicar(
    context,
    () => bloqueo.elegirEspera(elegida),
    tr('No se pudo guardar la preferencia.'),
  );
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

    Future<void> elegir(int nueva) => _aplicar(
      context,
      () => tema.elegirEscala(nueva),
      tr('El tamaño se aplicó, pero no se pudo guardar en el dispositivo.'),
    );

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
