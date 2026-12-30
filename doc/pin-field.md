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
