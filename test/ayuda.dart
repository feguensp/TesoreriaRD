import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tesoreria_rd/agenda.dart';
import 'package:tesoreria_rd/almacen.dart';
import 'package:tesoreria_rd/idioma.dart';
import 'package:tesoreria_rd/modelos.dart';
import 'package:tesoreria_rd/tema.dart';
import 'package:tesoreria_rd/lista_aportantes.dart';
import 'package:tesoreria_rd/ui/acceso.dart';
import 'package:tesoreria_rd/ui/agenda.dart';
import 'package:tesoreria_rd/ui/ajustes.dart';
import 'package:tesoreria_rd/ui/agregar_varios.dart';
import 'package:tesoreria_rd/ui/analisis.dart';
import 'package:tesoreria_rd/ui/aportantes.dart';
import 'package:tesoreria_rd/ui/cierre.dart';
import 'package:tesoreria_rd/ui/comunes.dart';
import 'package:tesoreria_rd/ui/conciliacion.dart';
import 'package:tesoreria_rd/ui/acerca.dart';
import 'package:tesoreria_rd/ui/configuracion.dart';
import 'package:tesoreria_rd/ui/conteo.dart';
import 'package:tesoreria_rd/ui/editar_programa.dart';
import 'package:tesoreria_rd/ui/formularios.dart';
import 'package:tesoreria_rd/ui/gestion_local.dart';
import 'package:tesoreria_rd/ui/iglesia.dart';
import 'package:tesoreria_rd/ui/informes.dart';
import 'package:tesoreria_rd/ui/inicio.dart';
import 'package:tesoreria_rd/ui/libro.dart';
import 'package:tesoreria_rd/ui/movimientos.dart';
import 'package:tesoreria_rd/ui/navegacion.dart';
import 'package:tesoreria_rd/ui/perfiles.dart';
import 'package:tesoreria_rd/ui/persona.dart';
import 'package:tesoreria_rd/ui/registrar.dart';
import 'package:tesoreria_rd/ui/respaldo.dart';
import 'package:tesoreria_rd/ui/vista_informe.dart';

/// Campo de texto por la etiqueta que lleva encima o al lado.
Finder campo(String etiqueta) => find.descendant(
  of: find.byWidgetPredicate(
    (w) =>
        (w is Etiquetado && w.etiqueta == etiqueta) || (w is CampoMonto && w.etiqueta == etiqueta),
  ),
  matching: find.byType(TextField),
);

class TemaEnMemoria extends PreferenciaTema {
  @override
  Future<void> elegirIdioma(Idioma nuevo) async {
    // Aplica el cambio; en las pruebas de pantalla no hay carpeta donde guardarlo.
    super.elegirIdioma(nuevo).ignore();
  }

  @override
  Future<void> elegirOrdenDirectorio(String orden) async =>
      super.elegirOrdenDirectorio(orden).ignore();

  @override
  Future<void> elegirAnimaciones(bool activas) async => super.elegirAnimaciones(activas).ignore();

  @override
  Future<void> elegirEscala(int nueva) async => super.elegirEscala(nueva).ignore();
}

/// Un libro con movimientos en enero, febrero y marzo.
void datosDePrueba() {
  // Nombres sin palabras españolas: todo lo español que aparezca es de la app.
  almacen.datos = Datos.inicial()
    ..iglesia = 'Test Church'
    ..distrito = 'North'
    ..zona = '4'
    ..asociacion = 'Central'
    ..tesorero = 'Person One'
    ..anciano = 'Person Two';
  almacen
    ..listo = true
    ..mes = 3;
  final l = almacen.libro;
  for (var m = 1; m <= 3; m++) {
    l.ingresos.add(
      Ingreso(
        id: 'i$m',
        sobreId: 's$m',
        recibo: '$m',
        fecha: DateTime(l.anio, m, 6),
        aportante: 'Ana',
        personaId: 'A001',
        conceptoId: idDiezmo,
        cuentaId: 'caja',
        monto: 500000,
      ),
    );
    l.egresos.add(
      Egreso(
        id: 'e$m',
        fecha: DateTime(l.anio, m, 10),
        cuentaId: 'popular',
        metodo: 'Cheque',
        categoriaId: 'cat0',
        monto: 90000,
      ),
    );
  }
  l.trasladosCuenta.add(
    TrasladoCuenta(
      id: 't',
      fecha: DateTime(l.anio, 3, 8),
      desdeId: 'caja',
      haciaId: 'popular',
      monto: 100,
    ),
  );
  l.conteos.add(Conteo(id: 'c', fecha: DateTime(l.anio, 3, 6), cantidades: {1000: 2}));
  almacen.datos.programar('Person One', {
    'clase': 'Tarea',
    'titulo': 'Conciliar banco',
    'inicio': fechaIso(DateTime.now()),
    'fin': '',
    'prioridad': 'Alta',
    'minutos': 480,
    'frecuencia': 'Mensual',
    'regla': reglas.first,
    'intervalo': 1,
    'responsable': 'Tesorería',
    'cuenta': '',
  });
}

/// Casi todas las pantallas, para recorrerlas en cada idioma y tamaño.
Map<String, Widget> pantallasDePrueba() => <String, Widget>{
  'inicio': const Scaffold(body: PantallaInicio(), bottomNavigationBar: BarraPrincipal()),
  for (final v in VistaLibro.values) 'libro $v': const Scaffold(body: PantallaLibro()),
  'movimientos': const Scaffold(body: VistaMovimientos()),
  'informes': const Scaffold(body: PantallaInformes()),
  'iglesia': const Scaffold(body: PantallaIglesia()),
  'datos': const FormIglesia(),
  'eliminar': const PantallaEliminar(),
  'configuración': const PantallaConfiguracion(),
  'acerca de': const PantallaAcerca(),
  'respaldo': const PantallaRespaldo(),
  'acceso': const Acceso(),
  'perfiles': const PantallaPerfiles(),
  'perfil nuevo': const FormPerfil(),
  'PIN nuevo': PantallaPin(titulo: 'PIN', nuevo: true, alCompletar: (_) async {}),
  'cierre': const PantallaCierre(),
  'análisis': const PantallaAnalisis(),
  'aportantes': const PantallaAportantes(),
  'aportante': const PantallaAportante('A001'),
  'elegir aportante': const ElegirAportante(),
  'agregar varios': const PantallaAgregarVarios(),
  'revisar lista': RevisarLista(leerListaDeTexto('Ana, Ruiz\nAna, Ruiz\nAna')),
  'revisar apellidos': const PantallaRevisarApellidos(),
  'conciliación': const PantallaConciliacion(),
  'conteo': const FormConteo(),
  'sobre': const FormIngreso(),
  'gasto': const FormEgreso(),
  'entre departamentos': const FormTrasladoDepto(),
  'entre cuentas': const FormTrasladoCuenta(),
  for (final v in ['Próximas', 'Mes', 'Alertas', 'Series', 'Historial', 'Proyección'])
    'agenda $v': PantallaAgenda(key: ValueKey(v), vista: v),
  'preferencias': const PreferenciasAgenda(),
  'tarea': const EditarPrograma(plantilla: 'Conciliar banco'),
  'ingreso programado': const EditarPrograma(clase: 'Ingreso'),
  'egreso programado': const EditarPrograma(clase: 'Egreso'),
  for (final s in Seccion.values) 'gestión ${s.name}': GestionLocal(s, key: ValueKey(s)),
  for (final x in Tipo.values) ...{
    'lista ${x.name}': ListaConfig(x),
    'config ${x.name}': FormConfig(x),
  },
  'informe mensual': VistaInforme.mensual(3),
  'informe remesa': VistaInforme.remesa(3),
  'informe anual': VistaInforme.anual(),
};
