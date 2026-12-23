import 'dart:js_interop';

@JS('window.location.reload')
external void _reloadPage();

/// On the web: reload the page.
void defaultReload(Object controller) => _reloadPage();
