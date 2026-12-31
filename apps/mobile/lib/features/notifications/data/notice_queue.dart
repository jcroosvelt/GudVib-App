// What waits to be told or done: what a push announced, and what was touched
// on a notification. Whoever next holds the keys of the phone deals with it.
import 'dart:convert';

import '../../auth/data/session_store.dart';

const _key = 'gudvib.notices';

typedef NoticeItem = Map<String, Object?>;

Future<List<NoticeItem>> _all(SessionStore store) async {
  final raw = await store.read(_key);
  if (raw == null) return [];
  try {
    return [
      for (final item in jsonDecode(raw) as List)
        if (item is Map<String, Object?>) item,
    ];
  } on FormatException {
    return [];
  }
}

Future<void> keepNotices(SessionStore store, List<NoticeItem> items) async {
  if (items.isEmpty) return;
  final all = [...await _all(store), ...items];
  // A phone off for long has no use for hundreds of them.
  final kept = all.length > 50 ? all.sublist(all.length - 50) : all;
  await store.write(_key, jsonEncode(kept));
}

Future<List<NoticeItem>> takeNotices(SessionStore store) async {
  final all = await _all(store);
  if (all.isNotEmpty) await store.delete(_key);
  return all;
}
