import 'package:flutter/foundation.dart';

/// Resolves a value based on the current platform.
///
/// Web-safe: checks [kIsWeb] first and never touches `dart:io`, so it compiles
/// and behaves correctly on all targets. Testable via
/// [debugDefaultTargetPlatformOverride].
abstract final class PlatformResolver {
  /// Returns the value matching the current platform, or [fallback].
  ///
  /// [web] wins on web builds regardless of the underlying browser platform.
  /// On iOS and macOS, the platform-specific [ios] / [macos] value wins when
  /// provided, otherwise [apple] is used as the shared Apple fallback, then
  /// [fallback].
  static T resolve<T>({
    required T fallback,
    T? apple,
    T? ios,
    T? macos,
    T? android,
    T? web,
    T? linux,
    T? windows,
    T? fuchsia,
  }) {
    if (kIsWeb) {
      return web ?? fallback;
    }

    return switch (defaultTargetPlatform) {
      TargetPlatform.iOS => ios ?? apple ?? fallback,
      TargetPlatform.macOS => macos ?? apple ?? fallback,
      TargetPlatform.android => android ?? fallback,
      TargetPlatform.linux => linux ?? fallback,
      TargetPlatform.windows => windows ?? fallback,
      TargetPlatform.fuchsia => fuchsia ?? fallback,
    };
  }
}
