// Acerca de: versión, autor, enlaces y licencias.
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../datos_app.dart';
import '../idioma.dart';
import 'adaptable.dart';
import 'comunes.dart';
import 'iconos.dart';

const derechosApp = '© 2026 $desarrolladorApp';

/// Lo abre el navegador: la app no tiene permiso de Internet.
Future<void> _abrirEnlace(BuildContext context, String direccion) async {
  var abierto = false;
  try {
    abierto = await launchUrl(Uri.parse(direccion), mode: LaunchMode.externalApplication);
  } catch (_) {
    // Sin navegador se avisa igual que si se negara a abrirlo.
  }
  if (!abierto && context.mounted) {
    aviso(context, tr('No se pudo abrir el navegador. La dirección es {0}', [direccion]));
  }
}

/// Las licencias de cada paquete, por orden alfabético.
Future<Map<String, List<LicenseEntry>>> _leerLicencias() async {
  final porPaquete = <String, List<LicenseEntry>>{};
  await for (final licencia in LicenseRegistry.licenses) {
    for (final paquete in licencia.packages) {
      (porPaquete[paquete] ??= []).add(licencia);
    }
  }
  final nombres = porPaquete.keys.toList()
    ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  return {for (final n in nombres) n: porPaquete[n]!};
}

class PantallaAcerca extends StatefulWidget {
  const PantallaAcerca({super.key});
  @override
  State<PantallaAcerca> createState() => _PantallaAcercaState();
}

class _PantallaAcercaState extends State<PantallaAcerca> {
  final _licencias = _leerLicencias();

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    Widget enlace(String titulo, Dibujo icono, String nota, String ruta) => Renglon(
      titulo,
      icono: icono,
      nota: nota,
      alTocar: () => _abrirEnlace(context, '$repositorioApp/$ruta'),
    );
    return Scaffold(
      appBar: AppBar(title: Text(tr('Acerca de'))),
      body: FutureBuilder(
        future: _licencias,
        builder: (context, carga) {
          final licencias = carga.data?.entries.toList() ?? const [];
          final cabeza = [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
              child: Text(nombreApp, style: t.headlineSmall),
            ),
            Grupo([
              Renglon(tr('Versión'), icono: Iconos.informacion, nota: versionApp),
              Renglon(tr('Desarrollador'), icono: Iconos.persona, nota: desarrolladorApp),
            ]),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
              child: Text('$derechosApp\nPowered by Flutter', style: t.bodySmall),
            ),
            Titulo(tr('Enlaces')),
            Grupo([
              enlace(
                tr('Privacidad'),
                Iconos.candado,
                tr('Qué datos guarda la app y dónde'),
                'blob/main/docs/POLICY_PRIVACY.md',
              ),
              enlace(
                tr('Seguridad'),
                Iconos.escudo,
                tr('Cómo se protegen y cómo avisar de un fallo'),
                'blob/main/docs/SECURITY.md',
              ),
              enlace(
                tr('Reportar un error'),
                Iconos.herramienta,
                tr('Es público: no incluya nombres, montos ni respaldos'),
                'issues',
              ),
            ]),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
              child: Text(
                tr('Se abren en el navegador, fuera de la app. La app no envía ningún dato.'),
                style: t.bodySmall,
              ),
            ),
            Titulo(
              licencias.isEmpty ? tr('Licencias') : tr('Licencias de {0} paquetes', [licencias.length]),
            ),
            if (licencias.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  carga.hasError ? tr('No se pudieron leer las licencias.') : tr('Cargando…'),
                ),
              ),
          ];
          return ListView.builder(
            padding: margen(context, arriba: 8),
            itemCount: cabeza.length + licencias.length,
            itemBuilder: (context, i) {
              if (i < cabeza.length) return cabeza[i];
              final MapEntry(key: paquete, value: textos) = licencias[i - cabeza.length];
              return InkWell(
                onTap: () => abrir(context, _TextoLicencia(paquete, textos)),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                    child: Row(
                      children: [
                        Expanded(child: Text(paquete)),
                        const SizedBox(width: 12),
                        Text(
                          textos.length == 1
                              ? tr('1 licencia')
                              : tr('{0} licencias', [textos.length]),
                          style: t.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _TextoLicencia extends StatelessWidget {
  const _TextoLicencia(this.paquete, this.licencias);
  final String paquete;
  final List<LicenseEntry> licencias;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(paquete)),
    body: ListView.separated(
      padding: margen(context, arriba: 8),
      itemCount: licencias.length,
      separatorBuilder: (_, _) => const Divider(height: 32),
      itemBuilder: (_, i) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final p in licencias[i].paragraphs)
            Padding(
              padding: EdgeInsetsDirectional.only(
                start: p.indent > 0 ? 16.0 * p.indent : 0,
                bottom: 8,
              ),
              child: Text(
                p.text,
                textAlign: p.indent == LicenseParagraph.centeredIndent ? TextAlign.center : null,
              ),
            ),
        ],
      ),
    ),
  );
}
