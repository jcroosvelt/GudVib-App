import 'package:http/http.dart' as http;

/// A browser uses its own proxy settings.
const canUseProxy = false;

http.Client platformClient() => http.Client();
