// "Refresh now" (SC-B): on the web the page reloads, so the newest build and
// everything on it load again; elsewhere the controller draws the view again
// from scratch (its viewGeneration changes the key of the whole screen).
export 'reload_stub.dart' if (dart.library.js_interop) 'reload_web.dart';
