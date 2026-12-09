import 'package:flutter/widgets.dart';

/// Whether motion under [context] should be skipped.
///
/// True when [MediaQueryData.disableAnimations] or
/// [MediaQueryData.reduceMotion] is set. iOS Reduce Motion sets only the
/// latter. [MediaQuery.fromView] fills both from the platform and notifies
/// its dependents when they change, so a [MediaQuery] override (a test, a
/// settings screen) wins and dependents rebuild on a change.
///
/// Registers [context] as a dependent of those two [MediaQuery] aspects.
bool reducedMotionOf(BuildContext context) =>
    (MediaQuery.maybeDisableAnimationsOf(context) ?? false) || (MediaQuery.maybeReduceMotionOf(context) ?? false);
