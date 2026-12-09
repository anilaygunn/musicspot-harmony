# MusicSpot (HarmonyOS) — AGC and signing setup

Everything in the project builds already. What is left needs your Huawei
developer account, so it has to be done from DevEco Studio and AppGallery
Connect by you — I cannot sign in to your account or register the app for you.

## Already done in the project

| | |
|---|---|
| Target API | `6.1.1(24)` in `build-profile.json5`, `minAPIVersion`/`targetAPIVersion` 24 in `AppScope/app.json5` |
| Bundle name | `app.musicspot.harmony` (must match AGC exactly) |
| `client_id` | **No longer needed** and removed — see the note below |
| Permissions | INTERNET, GET_NETWORK_INFO, LOCATION, APPROXIMATELY_LOCATION, CAMERA, VIBRATE in `entry/src/main/module.json5` |
| Deep links | `bopspot://drop/{id}` and `https://bopspot.app/drop/{id}` declared as skills |

The Map Kit documentation (Preparations, last updated 2026-09-08) states:

> Starting from HarmonyOS 5.0.2(14), you do not need to configure the public key
> fingerprint and client ID.

Since the project now targets 24, that step is gone. Map Kit is enabled per app
instead.

## Dev mode — no backend, no account

`entry/src/main/ets/dev/DevMode.ets` has one flag:

```ts
static readonly ENABLED: boolean = true;
```

While it is `true` the container is built with a canned HTTP client, canned
sockets and a fixed GPS fix, so the app never contacts `api.bopspot.app`. Sign
in with **any email** (anything containing `@`) and the OTP **`000000`** — any
six digits are accepted. Every screen comes up populated with seeded people,
drops, conversations and songs.

Only the two transport seams are swapped, so every repository, mapper and
ViewModel still runs for real. The map canvas still needs Map Kit enabled
(step 1 below); the pins on it are seeded.

**Set `ENABLED` to `false` before building anything you ship.**

## 1. AppGallery Connect

1. Sign in at AppGallery Connect and create a project, then an app inside it.
2. Give the app the package name **`app.musicspot.harmony`**. If you want a
   different one, change `bundleName` in `AppScope/app.json5` to match — the two
   must be identical or the kits will not resolve.
3. Open **Manage open capabilities** for that app and enable:
   - **Map Kit** — the map renders only once this is on
   - **Push Kit** — needed for the device token and notifications

*Verified for Map Kit from its Preparations page. For Push Kit I could not load
the equivalent page (the URL 404s), so confirm the Push entry on that same
Manage open capabilities screen.*

Map Kit can also be enabled straight from DevEco: **File > Project Structure >
Signing Configs > Enable open capabilities**, tick Map Kit, OK, Apply. Your
DevEco is 6.1.1, which is new enough for this path.

## 2. Signing

In DevEco: **File > Project Structure > Signing Configs** and tick
**Automatically generate signature**. Sign in with the same Huawei account.
DevEco writes the `signingConfigs` block into `build-profile.json5`; the
`"signingConfig": "default"` reference in the product already points at it, so
nothing else needs editing.

**Order matters with Map Kit.** The documentation is explicit:

> During app debugging, you must request a debug certificate, register a device,
> request a new debug profile after Map Kit is enabled, and sign your app
> manually.

So enable Map Kit **first**, then generate the signature. If you already
generated one, request a new debug profile afterwards or the map will fail at
runtime even though the build succeeds.

## 3. Verify

Build from the terminal without DevEco's UI:

```bash
cd ~/Desktop/bopspot-arkts && NODE_HOME=/Applications/DevEco-Studio.app/Contents/tools/node DEVECO_SDK_HOME=/Applications/DevEco-Studio.app/Contents/sdk /Applications/DevEco-Studio.app/Contents/tools/hvigor/bin/hvigorw --no-daemon -p product=default assembleHap
```

Once it runs on a device, these three checks cover the parts that depend on
configuration rather than code:

```bash
hdc shell hilog | grep "display face"
```
`Sora` means the bundled font registered; `system fallback` means it did not and
titles are using the system face.

```bash
hdc shell aa start -U bopspot://drop/123
```
Should open the drop sheet. The log line `deep link: ...` confirms the skill
matched.

The map tab is the test for AGC: if it shows an empty area, Map Kit is not
enabled for this bundle name, or the profile predates enabling it.

## Still not written

- **`PushExtensionAbility`** — only that extension sees a data message, so
  "suppress the banner for the chat I am reading" and "refresh the inbox when a
  push arrives" do not work yet. The state they need
  (`INotificationService.activeConversationId`) is already set by the chat
  screen.
- The profile overflow menu's **Notifications** item, which opened the system
  notification settings on iOS.

## Nothing is verified on a device yet

Every slice compiles and every `$r()` reference resolves, but layout, gesture
feel, the map marker snapshots and the photo editor's colour matrix have not
been looked at on a screen. Worth a pass in the Previewer or on a device.
