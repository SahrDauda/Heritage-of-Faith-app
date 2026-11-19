import 'package:flutter/services.dart';

/// Coordinates device orientation locks so reading/menu tabs remain steady in
/// portrait while Video and Live screens rotate freely into landscape.
class ScreenOrientation {
  ScreenOrientation._();

  static const List<DeviceOrientation> portraitOnly = [
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ];

  static const List<DeviceOrientation> videoOrientations = [
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ];

  static const List<DeviceOrientation> landscapeOnly = [
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ];

  static Future<void> lockPortrait() =>
      SystemChrome.setPreferredOrientations(portraitOnly);

  static Future<void> allowVideoRotation() =>
      SystemChrome.setPreferredOrientations(videoOrientations);

  static Future<void> forceLandscape() =>
      SystemChrome.setPreferredOrientations(landscapeOnly);
}
