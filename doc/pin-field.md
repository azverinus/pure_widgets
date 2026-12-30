# PIN and one-time code

`PurePinField` has two constructors. Choose by what the characters are, not by how the slots look.

| | `PurePinField` | `PurePinField.otp` |
| --- | --- | --- |
| Use | Unlock PIN, passcode | SMS or authenticator code |
| Builders receive | Filled slots, active slot, status | The same, plus the characters |
| Accessible value | Masked | Readable |
| Autofill default | None | `AutofillHints.oneTimeCode` |
| Keyboard learning | Off | Platform default |

```dart
PurePinField(
  length: 4,
  semanticLabel: 'PIN',
  onCompleted: unlock,
  builder: (context, state, slots) => Row(children: slots),
  slotBuilder: (context, slot) => Text(slot.isFilled ? '•' : '_'),
)

PurePinField.otp(
  length: 6,
  semanticLabel: 'Code from SMS',
  onCompleted: verify,
  builder: (context, state, slots) => Row(children: slots),
  slotBuilder: (context, slot) => Text(slot.character ?? '_'),
)
```

## Clipboard and completion

Both modes allow paste. Flutter's secret editor blocks copy and cut. For a custom menu, use
`EditableTextState.contextMenuButtonItems` rather than reading the controller to build clipboard actions.

Typing, autofill, paste and controller writes follow the same rules. `onChanged` receives normalized edits after
the frame. If you supply it, `onCompleted` waits one more frame so your callback can replace the code or remove
the field. Only the latest complete edit can finish. An exception in `onChanged` does not cancel completion. The
field never submits a request itself.

Switching a secret PIN to a one-time code drops callbacks still pending for the secret, so the new handlers never
receive it. The controller keeps its text, so clear it when you make that switch. Pending callbacks survive a switch
from a one-time code to a secret PIN.

Replacing a full code with a different one completes again, as does deleting a digit and re-entering it.
Moving the caret, repeating the same value, rebuilding or attaching a prefilled controller does not.

Do not attach a controller listener that adds characters the field rejects, such as spaces between digits. The
field reports the normalized code but cannot keep the controller's text normalized. Format the code in the slots.

When testing both callbacks, use `await tester.pumpAndSettle()` after input.

## Limits of masking

The editor and the slots are siblings. The visual builders receive masked snapshots and cannot look up the
internal editor as an ancestor. Masking protects the presentation and accessible value. It does not isolate code
running in the same app. The value still reaches:

- your code, through `controller`, `onChanged`, `onCompleted` and the `EditableTextState` given to `contextMenuBuilder`;
- the platform input method and autofill services. A platform can offer password autofill for any obscured field;
- debug dumps, if you supply a plain `TextEditingController`. Its `toString` prints the text. Omit `controller` and use
  the callbacks, or override `toString` in a subclass.

## Migrating from `obscureValue`

`obscureValue` only told the slot builder to draw a mask. The editor, its accessible value and the state snapshots still
held the plaintext.

| Before | After |
| --- | --- |
| `PurePinField(obscureValue: true, …)` | `PurePinField(…)` |
| `PurePinField(…)` with visible digits | `PurePinField.otp(…)` |
| `autofillHints: const [AutofillHints.oneTimeCode]` | `PurePinField.otp(…)`, where it is the default. The secret constructor ignores this hint. |
| `slot.obscureValue && slot.isFilled ? '•' : slot.character` | Secret: `slot.isFilled ? '•' : null`. Code: `slot.character` |
| `state.value` | Secret: read `controller` or `onChanged`. Code: `state.value`, now nullable |

Both constructors now validate their arguments in release builds, so they are no longer `const`. Remove `const` from
the call and from any enclosing constant expression. Supplying both `controller` and `initialValue`, or a `length`
below one, throws an `ArgumentError`.

Switching modes preserves the value and focus and reconnects the platform keyboard. Switching to OTP makes the
current value readable. Clear the controller first if the next mode should start empty.

## Widget tests

Secret PINs and obscured `PureTextField` widgets use an `EditableText` subclass to prevent Flutter from briefly
rendering the latest character. Flutter's `tester.enterText` looks for the exact SDK type. In a test with one
editor, focus it and send text through the test keyboard.

```dart
await tester.tap(find.byType(PurePinField));
await tester.pumpAndSettle();
tester.testTextInput.enterText('1234');
await tester.pump();
```

Use `find.bySubtype<EditableText>()` to locate either mode.
