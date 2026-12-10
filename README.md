# MusicSpot

Location-based music sharing for HarmonyOS. Drop a song at a place, see what
other people left nearby, check in so the map shows you live, and talk to the
people you find there.

Written in ArkTS for the HarmonyOS stage model, ported from an iOS SwiftUI app
with the same mechanics and the same visual design.

## Preview

Captured on the Pura 90 emulator, in the order a new user meets
them. Map tiles are blank because Map Kit is not registered yet (see
[Constraints and Restrictions](#constraints-and-restrictions)).

| Sign in | Verify | Map | Drop | Drop a song |
|---|---|---|---|---|
| <img src="docs/screenshots/01-sign-in.jpg" width="160"> | <img src="docs/screenshots/02-verify.jpg" width="160"> | <img src="docs/screenshots/03-map.jpg" width="160"> | <img src="docs/screenshots/04-drop-detail.jpg" width="160"> | <img src="docs/screenshots/05-drop-a-song.jpg" width="160"> |

| Feed | Messages | Chat | People | Profile |
|---|---|---|---|---|
| <img src="docs/screenshots/06-feed.jpg" width="160"> | <img src="docs/screenshots/07-messages.jpg" width="160"> | <img src="docs/screenshots/08-chat.jpg" width="160"> | <img src="docs/screenshots/09-people.jpg" width="160"> | <img src="docs/screenshots/10-profile.jpg" width="160"> |

# Use Cases

- **Sign in with email.** A one-time code is sent to the address. There are no
  passwords.
- **Set up a profile.** Onboarding asks for a name, a username, a bio, favourite
  artists and favourite tracks.
- **Drop a song.** Pick a track, add a note and a photo, and pin it to where you
  are standing.
- **Explore the map.** See songs other people dropped nearby and friends who
  have checked in. Tap a pin to open the drop or the person.
- **Check in.** Share your position live on the map while the app is open.
- **Read the feed.** Recent drops from people around you. Like, comment or
  report them.
- **Message people.** Direct chats over WebSocket. Message requests come from
  people you are not friends with yet.
- **Find friends.** Search by name or username, then send, accept or decline
  friend requests.
- **Stay safe.** Report drops and users, and block people from settings.

# Tech Stack

- **Language:** ArkTS on the HarmonyOS stage model, built with hvigor.
- **UI:** ArkUI with the V2 state model throughout (`@ObservedV2` / `@Trace` /
  `@ComponentV2` / `@Local` / `@Param` / `@Monitor`), never the V1 decorators.
- **Architecture:** MVVM with a hand-rolled DI container. Views read view
  models, view models hold repositories, and repositories own the wire format.
  The platform sits behind interfaces so it can be swapped. `Container` builds
  every repository and service once.
- **Huawei kits:**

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

# Directory Structure

```
musicspot/
├── AppScope/
│   ├── resources/
│   │   └── base/
│   │       ├── element/
│   │       │   └── string.json
│   │       └── media/
│   │           ├── app_icon.png
│   │           └── startIcon.png
│   └── app.json5
├── docs/
│   └── screenshots/
│       ├── 01-sign-in.jpg
│       ├── 02-verify.jpg
│       ├── 03-map.jpg
│       ├── 04-drop-detail.jpg
│       ├── 05-drop-a-song.jpg
│       ├── 06-feed.jpg
│       ├── 07-messages.jpg
│       ├── 08-chat.jpg
│       ├── 09-people.jpg
│       └── 10-profile.jpg
├── entry/
│   ├── src/
│   │   └── main/
│   │       ├── ets/
│   │       │   ├── core/
│   │       │   │   ├── events/
│   │       │   │   │   └── EventBus.ets
│   │       │   │   ├── net/
│   │       │   │   │   ├── ApiError.ets
│   │       │   │   │   ├── Endpoints.ets
│   │       │   │   │   ├── HttpClient.ets
│   │       │   │   │   ├── Json.ets
│   │       │   │   │   └── WebSocketService.ets
│   │       │   │   ├── platform/
│   │       │   │   │   ├── Haptics.ets
│   │       │   │   │   ├── ImageProcessor.ets
│   │       │   │   │   ├── LocationService.ets
│   │       │   │   │   ├── NotificationService.ets
│   │       │   │   │   └── PhotoPicker.ets
│   │       │   │   ├── storage/
│   │       │   │   │   ├── ImageDraft.ets
│   │       │   │   │   ├── KeyValueStore.ets
│   │       │   │   │   └── SecureStore.ets
│   │       │   │   └── util/
│   │       │   │       ├── AppEnv.ets
│   │       │   │       ├── DateUtil.ets
│   │       │   │       ├── Debouncer.ets
│   │       │   │       ├── Logger.ets
│   │       │   │       └── Strings.ets
│   │       │   ├── di/
│   │       │   │   └── Container.ets
│   │       │   ├── entryability/
│   │       │   │   └── EntryAbility.ets
│   │       │   ├── model/
│   │       │   │   ├── Drop.ets
│   │       │   │   ├── Dto.ets
│   │       │   │   ├── Message.ets
│   │       │   │   ├── Song.ets
│   │       │   │   └── User.ets
│   │       │   ├── repository/
│   │       │   │   ├── AuthRepository.ets
│   │       │   │   ├── ConversationRepository.ets
│   │       │   │   ├── DropRepository.ets
│   │       │   │   ├── FriendRepository.ets
│   │       │   │   ├── LocationRepository.ets
│   │       │   │   ├── MusicRepository.ets
│   │       │   │   ├── ReportRepository.ets
│   │       │   │   └── UserRepository.ets
│   │       │   ├── view/
│   │       │   │   ├── component/
│   │       │   │   │   ├── AsyncImage.ets
│   │       │   │   │   ├── BopTextField.ets
│   │       │   │   │   ├── BSButton.ets
│   │       │   │   │   ├── ChatBubble.ets
│   │       │   │   │   ├── CommentRow.ets
│   │       │   │   │   ├── ConversationRow.ets
│   │       │   │   │   ├── DropCard.ets
│   │       │   │   │   ├── MusicChip.ets
│   │       │   │   │   ├── MusicResultRow.ets
│   │       │   │   │   ├── OtpDigitBox.ets
│   │       │   │   │   ├── PersonIdentity.ets
│   │       │   │   │   ├── SearchField.ets
│   │       │   │   │   └── SongRow.ets
│   │       │   │   ├── pages/
│   │       │   │   │   └── Index.ets
│   │       │   │   ├── screen/
│   │       │   │   │   ├── auth/
│   │       │   │   │   │   ├── AuthFlow.ets
│   │       │   │   │   │   ├── EmailStep.ets
│   │       │   │   │   │   └── OtpStep.ets
│   │       │   │   │   ├── feed/
│   │       │   │   │   │   ├── DropDetailSheet.ets
│   │       │   │   │   │   └── FeedScreen.ets
│   │       │   │   │   ├── legal/
│   │       │   │   │   │   └── LegalDocumentScreen.ets
│   │       │   │   │   ├── map/
│   │       │   │   │   │   ├── CheckInConsentSheet.ets
│   │       │   │   │   │   ├── DropSongSheet.ets
│   │       │   │   │   │   ├── MapDropSheet.ets
│   │       │   │   │   │   ├── MapScreen.ets
│   │       │   │   │   │   └── MapUserSheet.ets
│   │       │   │   │   ├── messages/
│   │       │   │   │   │   ├── ChatScreen.ets
│   │       │   │   │   │   ├── MessageRequestsSheet.ets
│   │       │   │   │   │   └── MessagesScreen.ets
│   │       │   │   │   ├── onboarding/
│   │       │   │   │   │   ├── ArtistsStep.ets
│   │       │   │   │   │   ├── OnboardingFlow.ets
│   │       │   │   │   │   ├── ProfileStep.ets
│   │       │   │   │   │   ├── StepFooter.ets
│   │       │   │   │   │   ├── SummaryStep.ets
│   │       │   │   │   │   └── TracksStep.ets
│   │       │   │   │   ├── people/
│   │       │   │   │   │   └── PeopleScreen.ets
│   │       │   │   │   ├── photo/
│   │       │   │   │   │   └── PhotoEditorScreen.ets
│   │       │   │   │   ├── profile/
│   │       │   │   │   │   ├── EditProfileSheet.ets
│   │       │   │   │   │   ├── MusicTasteEditor.ets
│   │       │   │   │   │   ├── ProfileScreen.ets
│   │       │   │   │   │   └── ProfileTab.ets
│   │       │   │   │   ├── settings/
│   │       │   │   │   │   ├── BlockedUsersScreen.ets
│   │       │   │   │   │   └── ContactScreen.ets
│   │       │   │   │   ├── MainTab.ets
│   │       │   │   │   ├── ReportSheet.ets
│   │       │   │   │   └── Splash.ets
│   │       │   │   └── theme/
│   │       │   │       └── Theme.ets
│   │       │   └── viewmodel/
│   │       │       ├── AppState.ets
│   │       │       ├── AuthViewModel.ets
│   │       │       ├── ChatViewModel.ets
│   │       │       ├── FeedViewModel.ets
│   │       │       ├── MapViewModel.ets
│   │       │       ├── MessagesViewModel.ets
│   │       │       ├── OnboardingViewModel.ets
│   │       │       ├── PeopleViewModel.ets
│   │       │       └── ProfileViewModel.ets
│   │       ├── resources/
│   │       │   ├── base/
│   │       │   │   ├── element/
│   │       │   │   │   ├── color.json
│   │       │   │   │   └── string.json
│   │       │   │   ├── media/
│   │       │   │   │   ├── app_icon.png
│   │       │   │   │   ├── logo_musicspot.png
│   │       │   │   │   ├── spotify.png
│   │       │   │   │   └── startIcon.png
│   │       │   │   └── profile/
│   │       │   │       └── main_pages.json
│   │       │   ├── dark/
│   │       │   │   └── element/
│   │       │   │       └── color.json
│   │       │   ├── rawfile/
│   │       │   │   ├── fonts/
│   │       │   │   │   └── Sora-Variable.ttf
│   │       │   │   └── legal/
│   │       │   │       ├── privacy.json
│   │       │   │       └── terms.json
│   │       │   └── tr_TR/
│   │       │       └── element/
│   │       │           └── string.json
│   │       └── module.json5
│   ├── build-profile.json5
│   ├── hvigorfile.ts
│   ├── obfuscation-rules.txt
│   └── oh-package.json5
├── hvigor/
│   └── hvigor-config.json5
├── build-profile.json5
├── hvigorfile.ts
├── oh-package.json5
└── README.md
```

Roughly 13,400 lines of ArkTS across 89 files.

# Constraints and Restrictions

- **Map Kit needs registration.** The map only renders tiles once the app is
  registered in the HarmonyOS Developer Center.
- **Map markers.** The album artwork on map markers does not show yet: those
  pins are drawn as blank circles.
- **Not tested on real hardware.** The app has only run on the emulator and
  the previewer. Gesture feel, the map marker snapshots and the photo editor's
  colour matrix still need a run on a real device.
- **Push is not finished.** `PushExtensionAbility` is not written, and it is
  the only thing that sees a data message. Until then, the banner still shows
  for the chat you are reading, and the inbox does not refresh when a push
  arrives.
- **Notifications item.** The profile menu's **Notifications** item does
  nothing yet. On iOS it opened the system notification settings.
- **Drafts survive a crash.** The drop being composed, the unsent message and
  the half-filled onboarding profile are written to disk as you type. They are
  read back on every launch, so a crash, a force-stop or a background kill
  loses nothing. `preferences.putSync` only writes to memory and `flush()` is
  asynchronous, so a save is only real once the flush has been awaited.

## Requirements

- DevEco Studio 6.1.1 or later, with the HarmonyOS SDK.
- A HarmonyOS 6.1.1 (API 24) device or emulator.
- A Huawei developer account. You need it for signing, Map Kit and Push Kit.

# License

Copyright © 2026 Anil Aygun. All rights reserved.

This source code is proprietary. No part of it may be copied, modified,
distributed or used without written permission from the copyright holder.
