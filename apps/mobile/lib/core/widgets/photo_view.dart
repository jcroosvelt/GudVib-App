import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

/// A picture alone on the screen, to be looked at closely.
Future<void> viewPhoto(BuildContext context, Uint8List photo) =>
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: Colors.black,
            foregroundColor: Colors.white,
          ),
          body: Center(child: InteractiveViewer(child: Image.memory(photo))),
        ),
      ),
    );
