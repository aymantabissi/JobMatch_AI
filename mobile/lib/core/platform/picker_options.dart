// Picks the web version only when compiling for the browser.
export 'picker_options_stub.dart'
    if (dart.library.js_interop) 'picker_options_web.dart';
