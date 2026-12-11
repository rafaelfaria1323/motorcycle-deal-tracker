import 'user_agent_stub.dart'
    if (dart.library.js_interop) 'user_agent_web.dart'
    as impl;

/// The browser's `navigator.userAgent`; empty outside the browser.
String get userAgent => impl.userAgent;
