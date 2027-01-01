import 'package:flutter/foundation.dart';

/// iPhone o iPad. Las pruebas lo cambian con debugDefaultTargetPlatformOverride.
bool get esIOS => defaultTargetPlatform == TargetPlatform.iOS;
