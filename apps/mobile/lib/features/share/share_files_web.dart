import 'package:material_ui/material_ui.dart';

/// Nothing is shared to the web version.
Future<void> forgetShared(String path) async {}

Widget sharedImage(String path, Widget otherwise) => otherwise;
