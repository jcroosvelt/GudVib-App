import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import 'browser_screen.dart';

final _link = RegExp(r'(?:https?://|www\.)[^\s<>"]+', caseSensitive: false);

/// The links of a text, each with where it starts and ends. Punctuation that
/// ends a sentence is not part of an address.
List<(int, int, Uri)> findLinks(String text) {
  final found = <(int, int, Uri)>[];
  for (final match in _link.allMatches(text)) {
    final raw = match[0]!.replaceFirst(RegExp(r'[.,;:!?)\]»’]+$'), '');
    final uri = Uri.tryParse(
      raw.toLowerCase().startsWith('www.') ? 'https://$raw' : raw,
    );
    if (uri != null && uri.host.contains('.')) {
      found.add((match.start, match.start + raw.length, uri));
    }
  }
  return found;
}

/// Text whose links open in GudVib's own browser.
class LinkText extends StatefulWidget {
  const LinkText(this.text, {super.key, this.style});

  final String text;
  final TextStyle? style;

  @override
  State<LinkText> createState() => _LinkTextState();
}

class _LinkTextState extends State<LinkText> {
  final _taps = <TapGestureRecognizer>[];

  void _clear() {
    for (final tap in _taps) {
      tap.dispose();
    }
    _taps.clear();
  }

  @override
  void dispose() {
    _clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final links = findLinks(widget.text);
    if (links.isEmpty) return Text(widget.text, style: widget.style);
    _clear();
    final spans = <InlineSpan>[];
    var at = 0;
    for (final (start, end, uri) in links) {
      final tap = TapGestureRecognizer()..onTap = () => openLink(context, uri);
      _taps.add(tap);
      spans
        ..add(TextSpan(text: widget.text.substring(at, start)))
        ..add(
          TextSpan(
            text: widget.text.substring(start, end),
            recognizer: tap,
            style: const TextStyle(decoration: TextDecoration.underline),
          ),
        );
      at = end;
    }
    spans.add(TextSpan(text: widget.text.substring(at)));
    return Text.rich(TextSpan(children: spans), style: widget.style);
  }
}
