import 'package:flutter/material.dart';

/// Vistas de la pantalla Libro.
enum VistaLibro { movimientos, fondos, cuentas, cultos }

/// Página abierta en la barra inferior. Global para que un aviso de Inicio lleve al lugar exacto.
class Navegacion extends ChangeNotifier {
  static const inicio = 0, libro = 1, informes = 2, iglesia = 3;

  int _pagina = inicio;
  int get pagina => _pagina;
  VistaLibro _vista = VistaLibro.movimientos;
  VistaLibro get vista => _vista;

  void ir(int pagina, [VistaLibro? vista]) {
    _pagina = pagina;
    _vista = vista ?? _vista;
    notifyListeners();
  }
}

final navegacion = Navegacion();

void abrir(BuildContext context, Widget pantalla) {
  Navigator.push(context, MaterialPageRoute<void>(builder: (_) => pantalla));
}

/// Cierra lo que haya encima y muestra el Libro en una vista.
void irAlLibro(BuildContext context, VistaLibro vista) {
  Navigator.of(context).popUntil((r) => r.isFirst);
  navegacion.ir(Navegacion.libro, vista);
}
