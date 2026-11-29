# Focus blocking (Android)

Covers apps you choose (Instagram, WhatsApp, ...) with a "Stay focused" screen
while a Pomodoro focus block or a Focus clock study/gym/meditation session runs.
Everything stays on the device; nothing is sent anywhere.

## How it works
1. Settings > Focus blocking: choose apps, switch it on, allow the permissions.
2. Start a Pomodoro focus block (or open a Focus clock mode).
3. A foreground service checks the front app about twice a second. If it is a
   chosen app, a full-screen view is drawn over it. "Back to my task" returns to
   TODO Planner; "I need it" waits 15 s, then allows that app for 5 minutes (and
   is counted).
4. The service stops when the block ends, on pause/reset, or when you leave the
   screen.

## Schedules
Settings > Focus blocking > Schedules: add windows such as weekdays 9:00-17:00.
They start and stop blocking by themselves, even with the app closed and after
a reboot (an exact alarm is armed for the next edge). A window whose end is not
after its start runs past midnight (22:00-06:00 blocks the night). Pausing a
Pomodoro inside a window does not unblock; "I need it" passes survive until the
window ends. Needs the two required permissions and at least one chosen app.

## Permissions
| Permission | Why | Required |
|---|---|---|
| Usage access (`PACKAGE_USAGE_STATS`) | See which app is in front | yes |
| Display over other apps (`SYSTEM_ALERT_WINDOW`) | Draw the Stay focused screen | yes |
| Notification access (listener) | Remove notifications of blocked apps | no |
| Battery optimisation exemption | Stop phones killing the service | recommended |
| `FOREGROUND_SERVICE_SPECIAL_USE` | The service shows an ongoing "Focus mode is on" notification | yes (declared) |

The app lists only apps that have a launcher icon (`<queries>`), not
`QUERY_ALL_PACKAGES`.

## Google Play
- Declare the foreground service type "special use" with the subtype text in the
  manifest property and explain it in Play Console.
- Fill in the "Usage access" and "Display over other apps" permission
  declarations: the core feature is a user-started focus mode; no data leaves
  the device.
- Do not use an AccessibilityService for this: Play rejects it.

## Limits
- Anyone can switch a permission off in Android settings; the app can only warn.
- Detection can lag up to about 0.6 s, so a blocked app may flash before the
  cover appears.
- Phones that kill background services (Samsung, Xiaomi, ...) need the battery
  exemption.
- Never blocked: this app, the home screen, the phone/dialer, settings, system UI.

## Manual test checklist (schedules)
1. Add a schedule covering the current time (all days ticked). Within a second
   or so the "Focus mode is on" notification appears and a chosen app is covered.
2. Add one starting in 2 minutes: blocking starts by itself at that minute.
3. Delete it or switch it off: blocking stops.

## Manual test checklist
1. Settings > Focus blocking: pick Netflix (or any app), switch "Block apps while
   I focus" on, allow Usage access and Display over other apps, come back: both
   show a tick.
2. Pomodoro > Start. The page says "Distracting apps are blocked" and a "Focus
   mode is on" notification appears.
3. Open the chosen app: the Stay focused screen covers it.
4. "Back to my task" returns to TODO Planner. Opening the app again is blocked
   again.
5. "I need it": the button counts down 15 s, then "Open <app> for 5 minutes"
   opens it; the Settings screen shows the count.
6. Pause: the notification goes and the app opens normally.
7. With "Silence their notifications" on and Notification access allowed,
   notifications of the chosen apps disappear during a block.
8. Phone, Settings and the home screen are never covered.
