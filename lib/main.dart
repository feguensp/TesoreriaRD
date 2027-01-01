import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'almacen.dart';
import 'bloqueo.dart';
import 'idioma.dart';
import 'tema.dart';
import 'avisos_android.dart';
import 'ui/acceso.dart';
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
  WidgetsFlutterBinding.ensureInitialized();
  registrarLicencias();
  final tema = PreferenciaTema();
  await tema.cargar();
  await bloqueo.cargar();
  runApp(TesoreriaApp(tema: tema));
  almacen.addListener(avisosAndroid.actualizar);
  almacen.cargar();
  limpiarTemporales();
}

class TesoreriaApp extends StatelessWidget {
  const TesoreriaApp({super.key, required this.tema});
  final PreferenciaTema tema;

  @override
  Widget build(BuildContext context) {
    return TemaActual(preferencia: tema, child: const GuardiaBloqueo(child: _Aplicacion()));
  }
}

class _Aplicacion extends StatelessWidget {
  const _Aplicacion();
  @override
  Widget build(BuildContext context) {
    final tema = TemaActual.de(context);
    return MaterialApp(
      title: 'Tesorería ACD',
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
      builder: conBloqueo,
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
        if (almacen.reanudar() && mounted) {
          Navigator.of(context).popUntil((ruta) => ruta.isFirst);
        }
      },
      onResume: () {
        avisosAndroid.actualizar();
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
      builder: (context, _) {
        if (almacen.errorCarga != null) return const PantallaRecuperacion();
        if (!almacen.listo) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        if (!almacen.autorizado) return const Acceso();
        final error = almacen.errorGuardado;
        // Sin "const": así cada pantalla se redibuja cuando cambian los datos.
        final paginas = <Widget>[
          PantallaInicio(),
          PantallaLibro(),
          PantallaInformes(),
          PantallaIglesia(),
        ];
        return Scaffold(
          body: Column(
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
              Expanded(child: paginas[navegacion.pagina]),
            ],
          ),
          bottomNavigationBar: const BarraPrincipal(),
        );
      },
    );
  }
}
