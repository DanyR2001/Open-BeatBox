//! The one message of the BeatBox that cannot wait for the interface. All the others are read by
//! `lib/domain/controller.dart`; the numbers are described in `docs/protocol.md`.

pub const PAD_COUNT: u8 = 16;
const NOTE_ON: u8 = 0x90;
const PAD_BASE_NOTE: u8 = 52;

/// The pad that was pressed, counted from the bottom left, in Mode 1.
pub fn pressed_pad(message: &[u8]) -> Option<u8> {
    match *message {
        [NOTE_ON, key, value] if value > 0 => key
            .checked_sub(PAD_BASE_NOTE)
            .filter(|pad| *pad < PAD_COUNT),
        _ => None,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn only_pads_going_down() {
        assert_eq!(pressed_pad(&[0x90, 52, 127]), Some(0));
        assert_eq!(pressed_pad(&[0x90, 67, 127]), Some(15));
        for other in [
            &[0x90, 52, 0][..],
            &[0x80, 52, 127],
            &[0x90, 68, 1],
            &[0x91, 52, 1],
            &[0xf8],
        ] {
            assert_eq!(pressed_pad(other), None);
        }
    }
}
