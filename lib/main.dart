import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'almacen.dart';
import 'animaciones.dart';
import 'bloqueo.dart';
import 'datos_app.dart';
import 'idioma.dart';
import 'permisos.dart';
import 'tema.dart';
import 'avisos.dart';
import 'ui/acceso.dart';
import 'ui/adaptable.dart';
import 'ui/bienvenida.dart';
import 'ui/bloqueo.dart';
import 'ui/comunes.dart';
import 'ui/iconos.dart';
import 'ui/iglesia.dart';
import 'ui/informes.dart';
import 'ui/inicio.dart';
import 'ui/libro.dart';
import 'ui/navegacion.dart';
import 'ui/registrar.dart';
import 'ui/respaldo.dart';

Future<void> main() async {
  EnlaceApp.iniciar();
  registrarLicencias();
  final tema = PreferenciaTema();
  await tema.cargar();
  await bloqueo.cargar();
  runApp(TesoreriaApp(tema: tema));
  almacen.addListener(avisos.actualizar);
  almacen.cargar();
  limpiarTemporales();
}

class TesoreriaApp extends StatelessWidget {
  const TesoreriaApp({super.key, required this.tema});
  final PreferenciaTema tema;

  @override
  Widget build(BuildContext context) {
    return TemaActual(
      preferencia: tema,
      child: const GuardiaBloqueo(child: _Aplicacion()),
    );
  }
}

class _Aplicacion extends StatelessWidget {
  const _Aplicacion();
  @override
  Widget build(BuildContext context) {
    final tema = TemaActual.de(context);
    return MaterialApp(
      title: nombreApp,
      debugShowCheckedModeBanner: false,
      themeMode: tema.value,
      theme: temaTesoreria(Brightness.light, tema.fuente),
      darkTheme: temaTesoreria(Brightness.dark, tema.fuente),
      locale: Locale(idioma.name),
      supportedLocales: [for (final i in Idioma.values) Locale(i.name)],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) => CierraTeclado(child: Escalado(child: conBloqueo(context, child))),
      home: const Inicio(),
    );
  }
}

class Inicio extends StatefulWidget {
  const Inicio({super.key});
  @override
  State<Inicio> createState() => _InicioState();
}

class _InicioState extends State<Inicio> {
  late final AppLifecycleListener _ciclo;
  @override
  void initState() {
    super.initState();
    _ciclo = AppLifecycleListener(
      onHide: almacen.ocultar,
      onShow: () {
        // Las pantallas abiertas encima de Inicio no vuelven a comprobar el permiso.
        if (almacen.reanudar(bloqueo.espera) && mounted) {
          Navigator.of(context).popUntil((ruta) => ruta.isFirst);
        }
      },
      onResume: () {
        avisos.actualizar();
        if (mounted) setState(() {});
      },
    );
  }

  @override
  void dispose() {
    _ciclo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([almacen, navegacion]),
      builder: (context, _) => Aparecer(
        (almacen.errorCarga != null, almacen.listo, almacen.nuevo, almacen.rol),
        child: _contenido(context),
      ),
    );
  }

  Widget _contenido(BuildContext context) {
    if (almacen.errorCarga != null) return const PantallaRecuperacion();
    if (!almacen.listo) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (almacen.nuevo) return const PantallaBienvenida();
    if (!almacen.puede(Permiso.ver)) return const Acceso();
    final error = almacen.errorGuardado;
    // Sin "const": así cada pantalla se redibuja cuando cambian los datos.
    final paginas = <Widget>[
      PantallaInicio(),
      PantallaLibro(),
      PantallaInformes(),
      PantallaIglesia(),
    ];
    final pantalla = MediaQuery.of(context);
    final ancha = pantalla.size.width >= anchoBarraLateral;
    final lateral = ancha ? BarraPrincipal.ancho + pantalla.padding.left : 0.0;
    final contenido = Column(
      children: [
        if (error != null)
          SafeArea(
            bottom: false,
            child: Container(
              width: double.infinity,
              color: Theme.of(context).colorScheme.errorContainer,
              padding: const EdgeInsets.all(8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      error,
                      style: TextStyle(color: Theme.of(context).colorScheme.onErrorContainer),
                    ),
                  ),
                  IconButton(
                    tooltip: tr('Descartar aviso'),
                    color: Theme.of(context).colorScheme.onErrorContainer,
                    icon: const Icono(Iconos.quitar),
                    onPressed: almacen.descartarError,
                  ),
                ],
              ),
            ),
          ),
        Expanded(
          child: Aparecer(navegacion.pagina, child: paginas[navegacion.pagina]),
        ),
      ],
    );
    return Scaffold(
      body: Row(
        children: [
          if (ancha) const BarraPrincipal(lateral: true),
          // Con clave: al girar la pantalla, la página conserva su estado.
          Expanded(
            key: const ValueKey('contenido'),
            child: MediaQuery(
              // Las páginas miden el ancho que les queda.
              data: pantalla.copyWith(
                size: Size(pantalla.size.width - lateral, pantalla.size.height),
                padding: ancha ? pantalla.padding.copyWith(left: 0) : null,
              ),
              child: contenido,
            ),
          ),
        ],
      ),
      bottomNavigationBar: ancha ? null : const BarraPrincipal(),
    );
  }
}
