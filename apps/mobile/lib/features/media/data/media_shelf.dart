/// The GudVib folders among the phone's files. A browser has none.
library;

export 'media_shelf_io.dart'
    if (dart.library.js_interop) 'media_shelf_web.dart';
export 'shelf_names.dart';
