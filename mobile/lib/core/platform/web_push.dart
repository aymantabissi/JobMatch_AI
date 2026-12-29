// Web Push in the browser only (web/push.js). Android / desktop: the stub
// says "not supported".
export 'web_push_stub.dart' if (dart.library.js_interop) 'web_push_web.dart';
