import 'package:flutter/widgets.dart';

/// Whether the reader asked for text so large that a list tile cannot hold a
/// control beside its title: the control then goes under it.
bool largeText(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(10) > 13;
