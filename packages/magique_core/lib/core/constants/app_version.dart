/// Magique Business Operating System (MBOS) Enterprise Version Information.
class AppVersion {
  const AppVersion._();

  /// Semantic Version: MAJOR.MINOR.PATCH (optionally +BUILD injected at CI build time)
  static const String version = String.fromEnvironment(
    'APP_VERSION',
    defaultValue: '2.0.0',
  );

  /// Immutable Release Build Identifier
  static const String build = '20261128.1';

  /// Software Edition Tier
  static const String edition = 'Enterprise Edition';

  /// Release Tag
  static const String releaseTag = 'v2.0.0-ENTERPRISE';

  /// Release Date (YYYY-MM-DD)
  static const String releaseDate = '2026-11-28';

  /// Full display string (e.g. "v2.0.0 (Enterprise Edition)")
  static String get fullDisplay => 'v$version ($edition)';

  /// Compact display string (e.g. "MBOS v2.0.0")
  static String get compactDisplay => 'MBOS v$version';

  /// Long enterprise badge (e.g. "v2.0.0 • Build 20261128.1")
  static String get buildBadge => 'v$version • Build $build';
}
