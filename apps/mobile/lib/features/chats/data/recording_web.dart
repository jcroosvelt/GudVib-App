import 'package:http/http.dart' as http;
import 'package:web/web.dart' as web;

/// The browser keeps the recording in memory.
Future<String> recordingPath() async => '';

Future<List<int>> takeRecording(String path) async {
  final response = await http.get(Uri.parse(path));
  web.URL.revokeObjectURL(path);
  return response.bodyBytes;
}
