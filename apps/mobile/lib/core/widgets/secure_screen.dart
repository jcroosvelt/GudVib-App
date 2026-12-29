import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

const screenChannel = MethodChannel('gudvib/screen');

var _holders = 0;

Future<void> _apply() async {
  // Only Android lets an app refuse screenshots and recordings.
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
  try {
    await screenChannel.invokeMethod('secure', _holders > 0);
  } on PlatformException {
    // The screen then stays as it was.
  } on MissingPluginException {
    // No native side (tests).
  }
}

/// While [block] is shown, the screen cannot be captured.
class SecureScreen extends StatefulWidget {
  const SecureScreen({super.key, required this.block, required this.child});

  final bool block;
  final Widget child;

  @override
  State<SecureScreen> createState() => _SecureScreenState();
}

class _SecureScreenState extends State<SecureScreen> {
  var _held = false;

  void _set(bool on) {
    if (on == _held) return;
    _held = on;
    _holders += on ? 1 : -1;
    _apply();
  }

  @override
  void initState() {
    super.initState();
    _set(widget.block);
  }

  @override
  void didUpdateWidget(SecureScreen old) {
    super.didUpdateWidget(old);
    _set(widget.block);
  }

  @override
  void dispose() {
    _set(false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
