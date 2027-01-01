import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tesoreria_acd/ui/comunes.dart';

/// Campo de texto por la etiqueta que lleva encima o al lado.
Finder campo(String etiqueta) => find.descendant(
  of: find.byWidgetPredicate(
    (w) =>
        (w is Etiquetado && w.etiqueta == etiqueta) ||
        (w is CampoMonto && w.etiqueta == etiqueta),
  ),
  matching: find.byType(TextField),
);
