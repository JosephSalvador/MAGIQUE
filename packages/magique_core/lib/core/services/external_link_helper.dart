// Conditional export for opening external URLs or triggering browser file downloads cleanly
export 'external_link_stub.dart' if (dart.library.html) 'external_link_web.dart';
