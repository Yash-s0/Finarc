# Finarc Play Data Safety Guidance (Draft)

_Last updated: 2026-12-27_

## Intended Play-safe release behavior
- Offline-first, local-only storage.
- No backend upload in v1.
- No cloud sync in v1.
- Optional SMS permissions and receiver may be used for local transaction SMS detection and 60-day SMS recovery when enabled by the user.
- Optional notification access may be used for local transaction-like notification detection when enabled by the user.

## Suggested Play Console Data Safety posture
Use final answers only after verifying the exact shipped binary and privacy policy URL.

1. Data collected
- If Play release truly does not transmit user data off-device, answer that data is not collected.

2. Data shared
- No data shared with third parties.

3. Processing scope
- Financial/accounting data is handled locally on-device for app functionality.

4. Backups/exports
- Disclose that users can export local data files manually and that exported files are user-controlled.

5. Permissions
- `POST_NOTIFICATIONS` may be used for local reminders/alerts.
- Play release may declare `READ_SMS`/`RECEIVE_SMS` for local transaction SMS recovery and detection.
- Play-safe release may declare a `NotificationListenerService` for optional, user-enabled local notification detection.
- SMS and notification detection should be disclosed as local-only. Detected transactions need confirmation; card bill notices and Amazon Pay balance messages update the bill or wallet directly.
- Notification detection also covers financial notifications from Gmail, Outlook, Samsung Email, and WhatsApp. Do not state that chat and email apps are ignored.
- `NFC` is used only while the user has the Add Card tap prompt open, to read a contactless card's number on-device. Only the last 4 digits and card network are saved. NFC hardware is optional (`required="false"`).

## Plugin telemetry check
Current project dependencies reviewed in `pubspec.yaml` do not indicate analytics SDK/network telemetry by default.
- `package_info_plus`, `path_provider`, `drift`, `flutter_riverpod`, `go_router`, `intl` are not analytics SDKs.

Action: Re-verify before submission if dependencies change.
