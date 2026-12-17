// Conditional export for Native Android In-App APK download & package installer launcher
export 'android_updater_stub.dart' if (dart.library.io) 'android_updater_io.dart';
