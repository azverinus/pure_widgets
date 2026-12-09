import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pure_widgets/src/utils/platform_resolver.dart';

void main() {
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
  });

  T resolveAll<T>({required T fallback, T? apple, T? ios, T? macos}) =>
      PlatformResolver.resolve(fallback: fallback, apple: apple, ios: ios, macos: macos);

  group('PlatformResolver', () {
    test('platform-specific value wins on its platform', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      expect(resolveAll(fallback: 'f', apple: 'a', ios: 'i', macos: 'm'), 'i');

      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      expect(resolveAll(fallback: 'f', apple: 'a', ios: 'i', macos: 'm'), 'm');

      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      expect(PlatformResolver.resolve(fallback: 'f', android: 'droid'), 'droid');

      debugDefaultTargetPlatformOverride = TargetPlatform.linux;
      expect(PlatformResolver.resolve(fallback: 'f', linux: 'l'), 'l');

      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      expect(PlatformResolver.resolve(fallback: 'f', windows: 'w'), 'w');

      debugDefaultTargetPlatformOverride = TargetPlatform.fuchsia;
      expect(PlatformResolver.resolve(fallback: 'f', fuchsia: 'fu'), 'fu');
    }, testOn: 'vm');

    test('apple is the shared fallback for iOS and macOS', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      expect(resolveAll(fallback: 'f', apple: 'a'), 'a');

      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      expect(resolveAll(fallback: 'f', apple: 'a'), 'a');

      // apple does not leak onto other platforms.
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      expect(resolveAll(fallback: 'f', apple: 'a'), 'f');
    }, testOn: 'vm');

    test('web wins on web whatever the target platform', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      expect(resolveAll(fallback: 'f', apple: 'a', ios: 'i'), 'f');
      expect(PlatformResolver.resolve(fallback: 'f', ios: 'i', web: 'web'), 'web');
    }, testOn: 'browser');

    test('falls back when nothing matches', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      expect(PlatformResolver.resolve(fallback: 42), 42);
    });
  });
}
