import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'app/startup.dart';
import 'core/platform/browser_back.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Pages opened with `push` (a listing, the pages from Mais) show their
  // own address, so a reload or a shared address opens them again.
  GoRouter.optionURLReflectsImperativeAPIs = true;
  watchBrowserBack();
  runApp(const Startup());
}
