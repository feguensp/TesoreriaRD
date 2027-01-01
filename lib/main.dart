import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'almacen.dart';
import 'bloqueo.dart';
import 'tema.dart';
import 'avisos_android.dart';
import 'ui/ajustes.dart';
import 'ui/bloqueo.dart';
import 'ui/comunes.dart';
import 'ui/gestion_local.dart';
import 'ui/departamentos.dart';
import 'ui/informes.dart';
import 'ui/movimientos.dart';
import 'ui/respaldo.dart';
import 'ui/tablero.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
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
    return MaterialApp(
      title: 'Tesorería ACD',
      debugShowCheckedModeBanner: false,
      themeMode: TemaActual.de(context).value,
      theme: temaTesoreria(Brightness.light),
      darkTheme: temaTesoreria(Brightness.dark),
      locale: const Locale('es'),
      supportedLocales: const [Locale('es')],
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

  int _pagina = 0;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: almacen,
      builder: (context, _) {
        if (almacen.errorCarga != null) return const PantallaRecuperacion();
        if (!almacen.listo) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        if (!almacen.autorizado) return const Acceso();
        final error = almacen.errorGuardado;
        // Sin "const": así cada pantalla se redibuja cuando cambian los datos.
        final paginas = <Widget>[
          PantallaTablero(),
          PantallaMovimientos(),
          PantallaDepartamentos(),
          PantallaInformes(),
          PantallaAjustes(),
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
                          tooltip: 'Descartar aviso',
                          color: Theme.of(context).colorScheme.onErrorContainer,
                          icon: const Icon(Icons.close),
                          onPressed: almacen.descartarError,
                        ),
                      ],
                    ),
                  ),
                ),
              Expanded(child: paginas[_pagina]),
            ],
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _pagina,
            onDestinationSelected: (i) => setState(() => _pagina = i),
            destinations: const [
              NavigationDestination(icon: Icon(Icons.dashboard), label: 'Tablero'),
              NavigationDestination(icon: Icon(Icons.swap_vert), label: 'Registros'),
              NavigationDestination(icon: Icon(Icons.groups), label: 'Deptos.'),
              NavigationDestination(icon: Icon(Icons.description), label: 'Informes'),
              NavigationDestination(icon: Icon(Icons.menu), label: 'Más'),
            ],
          ),
        );
      },
    );
  }
}
