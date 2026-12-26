import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme.dart';
import 'avatar.dart';

/// A status, full screen. It is only ever shown after touching it. Demo
/// content: statuses have no server yet.
void openStatus(BuildContext context, String name, {bool group = false}) {
  Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute<void>(
      builder: (context) => Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Column(
            children: [
              const Padding(
                padding: EdgeInsets.all(Spacing.s),
                child: LinearProgressIndicator(value: 0.4),
              ),
              Row(
                children: [
                  const BackButton(color: Colors.white),
                  Avatar(name, radius: 20, group: group),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      name,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              Expanded(
                child: Center(
                  child: Image.asset(
                    'assets/demo/beach.jpg',
                    fit: BoxFit.contain,
                    excludeFromSemantics: true,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
