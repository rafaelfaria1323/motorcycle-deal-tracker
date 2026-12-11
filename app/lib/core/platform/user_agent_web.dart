import 'dart:js_interop';

@JS('navigator.userAgent')
external JSString get _userAgent;

String get userAgent => _userAgent.toDart;
