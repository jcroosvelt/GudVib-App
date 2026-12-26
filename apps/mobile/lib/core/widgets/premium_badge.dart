import 'package:material_ui/material_ui.dart';

/// Demo content until subscriptions exist on the server. It marks a Premium
/// subscription, not a checked identity.
const demoPremium = {'Marie Dérilus', 'Jean Baptiste'};

/// A name, followed by the verification badge of Premium accounts.
class PremiumName extends StatelessWidget {
  const PremiumName(this.name, {super.key, this.style});

  final String name;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Flexible(
        child: Text(
          name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: style,
        ),
      ),
      if (demoPremium.contains(name))
        const Padding(
          padding: EdgeInsets.only(left: 4),
          child: Icon(
            Icons.verified,
            size: 16,
            color: Color(0xFF1D9BF0),
            semanticLabel: 'Compte Premium',
          ),
        ),
    ],
  );
}
