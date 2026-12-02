import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'browser_pops.dart';

@JS('window.history.state')
external JSAny? get _historyState;

@JS('window.history.back')
external void _back();

@JS('window.addEventListener')
external void _addEventListener(JSString type, JSFunction listener);

final _pops = BrowserPops();
var _watching = false;

/// Flutter's web history tags each entry it adds with `serialCount`
/// (0 = the first one it saw), so above 0 the entry before is the app's.
bool browserBack() {
  final state = _historyState;
  if (state == null || !state.isA<JSObject>()) return false;
  final count = (state as JSObject).getProperty<JSAny?>('serialCount'.toJS);
  if (count == null || !count.isA<JSNumber>()) return false;
  if ((count as JSNumber).toDartDouble <= 0) return false;
  _pops.appBack();
  _back();
  return true;
}

void watchBrowserBack() {
  if (_watching) return;
  _watching = true;
  // Every listener of one event runs before the app handles the pop, so
  // the order against Flutter's own doesn't matter.
  _addEventListener(
    'popstate'.toJS,
    ((JSAny? _) => _pops.popped(DateTime.now())).toJS,
  );
}

bool browserPopping() => _pops.popping(DateTime.now());
