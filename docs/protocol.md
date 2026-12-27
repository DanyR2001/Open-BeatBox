# BeatBox MIDI protocol, Mode 1

The box is a class-compliant USB MIDI device. In Mode 1, the mode it powers on in, everything is sent
on channel 1. Decoded by [`rust/src/controller.rs`](../rust/src/controller.rs).

| Control          | Message       | Number                                                   | Value                   |
| ---------------- | ------------- | -------------------------------------------------------- | ----------------------- |
| Pads             | Note on / off | 52–67, bottom left first, then left to right and upwards | always 127              |
| Side buttons 1–7 | CC            | 30–36                                                    | 127 pressed, 0 released |
| Shift            | CC            | 43                                                       | 127 pressed, 0 released |
| Knob turn 1–4    | CC            | 75–78                                                    | 127 right, 0 left       |
| Knob press 1–4   | CC            | 39–42                                                    | 127 pressed, 0 released |
| Joystick X       | CC            | 73                                                       | 0–127, about 64 at rest |
| Joystick Y       | CC            | 74                                                       | 0–127, about 64 at rest |
| Joystick press   | CC            | 37                                                       | 127 pressed, 0 released |

## Things to know

- **Pad numbers and note numbers run in different directions.** The box has 1 printed at the top left,
  but note 52 is the bottom left pad, printed 13. `flipRows` converts between the two.
- **The speakers are another USB device.** According to the assembly manual the amplifier board holds a
  USB hub, a USB sound card and a 2 × 20 W amplifier. Audio for them is ordinary USB audio, not MIDI.
- **The pads are not velocity sensitive.** They are switches.
- **The knobs are relative.** Each message is one small movement, with no position. One click sends
  about four messages.
- **Shift + joystick press switches mode.** Mode 2 sends notes instead: pads from note 20, moving by
  16, and the other buttons on notes 4–15. The app ignores them and shows how to go back. An orange
  light at the top right of the box means Mode 2.
- **The box does not listen.** The stock firmware ignores incoming MIDI, so an app cannot control the
  lights. That would need a different firmware, flashed with an ISP programmer such as an Arduino
  Uno. Playing in Mode 1 needs none of this.
- **Firmware 2.4 has a turbo.** Shift + a held pad repeats the note, every 50 ms unless knob 4 changes
  it. The app reads Shift + pad as "select", which repeats without harm.
- **Early units may lag on Android.** Rhythmo published a firmware fix for it in 2021.

## Where this comes from

The numbers agree across three independent places: the behaviour of the original Rhythmo Lab app, a
published controller mapping for Melodics, and the original firmware as archived in
[julesdg6/br-beatbox](https://github.com/julesdg6/br-beatbox). In December 2026 a physical unit was
checked in Chrome on a Mac: all 39 controls arrived as described, with nothing unexpected.
