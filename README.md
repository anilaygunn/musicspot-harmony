# MusicSpot

Location-based music sharing for HarmonyOS. Drop a song at a place, see what
other people left nearby, check in so the map shows you live, and talk to the
people you find there.

Written in ArkTS for the HarmonyOS stage model, ported from an iOS SwiftUI app
with the same mechanics and the same visual design.

## Status

Everything compiles against HarmonyOS 6.1.1 (API 24) with no ArkTS warnings,
and every screen of the original app is built. What has not happened yet is a
run on real hardware: layout, gesture feel, the map marker snapshots and the
photo editor's colour matrix have only been seen in the previewer.

Map Kit needs the app registered in the HarmonyOS Developer Center before it
will render tiles — see [SETUP.md](SETUP.md).

## Architecture

MVVM with a hand-rolled DI container. Nothing reaches outside its layer: views
read view models, view models hold repositories, repositories own the wire
format, and the platform lives behind interfaces so it can be swapped.

```
entry/src/main/ets/
  core/         19 files   networking, storage, platform wrappers, utilities
  model/         5 files   domain types and their DTO mappers
  repository/    8 files   one per resource, DTO in, model out
  di/            1 file    the container; the only place anything is wired
  viewmodel/     9 files   @ObservedV2 state, one per feature
  view/         47 files   ArkUI screens and components
  dev/           2 files   offline stand-ins for the transports
```

Roughly 15,600 lines of ArkTS across 92 files.

State is ArkUI's V2 model throughout (`@ObservedV2` / `@Trace` /
`@ComponentV2` / `@Local` / `@Param` / `@Monitor`), never the V1 decorators.

### Why the container exists

`Container` builds every repository and every platform service once, and the
view models take theirs through the constructor. That is what makes dev mode
possible: swapping three seams — the HTTP client, the WebSocket service and the
location service — turns the whole app offline while every repository, mapper
and view model keeps running for real.

## Huawei kits

| Kit | Used for |
|---|---|
| Map Kit | the map, markers, camera, marker taps |
| Location Kit | the user's position and check-in streaming |
| Push Kit | device token and notification routing |
| Asset Store Kit | the auth token, in the system credential store |
| Network Kit | HTTP and the two WebSocket channels |
| ArkData (preferences) | drafts, flags, cached lists |
| Media Library Kit / Camera Kit | picking and taking photos |
| Image Kit / ArkGraphics | resizing, encoding, the photo editor's filters |
| Notification Kit | local notifications |

## Drafts survive a crash

A dead process takes every draft with it, and a draft is the one thing on
screen with no second copy: the drop being composed, the unsent message, the
half-filled onboarding profile. Everything else comes back from the server.

Rather than `appRecovery`, which binds the behaviour to how the app died, those
values are written to disk as the user produces them and read back
unconditionally on every launch. No crash detection anywhere — the crash case
falls out of that, along with the force-stop, the background kill and the
ordinary close.

The trap worth knowing if you borrow this: `preferences.putSync` writes to an
in-memory object and `flush()` is asynchronous, so a `put` that does not await
the flush has scheduled a save rather than made one.

## Building

```bash
NODE_HOME=/Applications/DevEco-Studio.app/Contents/tools/node \
DEVECO_SDK_HOME=/Applications/DevEco-Studio.app/Contents/sdk \
/Applications/DevEco-Studio.app/Contents/tools/hvigor/bin/hvigorw \
  --no-daemon -p product=default assembleHap
```

Or open the project in DevEco Studio and press Run. Installing on a device
needs a signing configuration; [SETUP.md](SETUP.md) covers it.

## Dev mode

`entry/src/main/ets/dev/DevMode.ets` has an `ENABLED` flag. While it is on the
app never contacts the backend: any email signs in, the OTP is `000000`, and
the feed, map, messages and profile come from seeded fixtures. Writes echo what
was sent, so a dropped song comes back as that song and a saved profile keeps
the fields you changed, for as long as the process lives.

The map canvas is still real Map Kit and still needs the registration above;
only the pins on it are seeded.

**Set `ENABLED` to `false` before building anything you ship.**

## Not written yet

- `PushExtensionAbility`, which is the only thing that sees a data message, so
  "suppress the banner for the chat I am reading" and "refresh the inbox when a
  push arrives" do not work yet.
- The profile overflow menu's **Notifications** item, which opened the system
  notification settings on iOS.
