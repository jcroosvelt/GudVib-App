/// Whether the phone is held to the ear, from its proximity sensor. While
/// listened to, the screen turns off at the ear, as during a call.
library;

export 'proximity_io.dart' if (dart.library.js_interop) 'proximity_web.dart';
