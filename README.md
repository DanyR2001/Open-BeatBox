# Open BeatBox

Open-source studio for the BeatBox by Rhythmo, on Android, macOS, Windows and iOS with one code base:
pads, sequencer, song, sampler, mixer with effects, and projects that save themselves.

## How it is made

```
BeatBox ─▶ MIDI driver ─▶ Rust engine ─▶ speakers
                              ▲ │
             notes, on time   │ ▼ what was pressed, and when
                      Flutter application
```

A pad on the box never waits for the application: the engine already knows what each pad plays. The
audio thread receives everything through a lock-free queue and never allocates. The sequencer hands
its notes over a little in advance, each with its exact time.

Inner layers know nothing about the outer ones.

| Where              | What                                                                   |
| ------------------ | ---------------------------------------------------------------------- |
| `lib/domain/`      | projects, patterns, songs, clock, scales and the messages of the box   |
| `lib/application/` | what the app does: `studio.dart` puts the parts together               |
| `lib/adapters/`    | the border with Rust, and files on disk                                |
| `lib/ui/`          | the interface; every text is in `strings.dart`, in English and Italian |
| `rust/src/`        | voices, effects, MIDI and speakers; `lib.rs` is the border with Dart   |

The protocol of the box is in `docs/protocol.md`. MIDI uses
[midir](https://github.com/Boddlnagg/midir), audio uses [cpal](https://github.com/RustAudio/cpal) and
files are read by [Symphonia](https://github.com/pdeljanov/Symphonia), which is under the MPL 2.0.

## The delay on the BeatBox page

It goes from the moment the MIDI driver delivers the hit to the moment the system expects the sound
at the output. The time inside the box, along the cable and inside the sound card is not included.

## Build

Install [Flutter](https://docs.flutter.dev/get-started/install) and [rustup](https://rustup.rs).
Flutter compiles the Rust engine by itself.

```sh
flutter run --release        # on the device that is connected
flutter test                 # interface, and its border with Rust
(cd rust && cargo test)      # engine
```

## Known limits

- Android 10 or later. On iPhone and iPad the system chooses the output, not the app.
- On macOS and Windows the app is not signed, so the system warns before opening it.

## Signing Android releases

Android installs an update only when it has the signature of the version already there. The key is
not in this repository. The CI workflow reads it from the secrets `ANDROID_KEYSTORE` (the keystore
in base64), `ANDROID_KEYSTORE_PASSWORD` and `ANDROID_KEY_ALIAS`. On your own computer, write
`storeFile`, `storePassword`, `keyAlias` and `keyPassword` in `android/key.properties`, which git
ignores. Without a key the app is signed with the debug key of the computer that builds it.
