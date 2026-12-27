//! A piece of sound on its way to the interface, and files turned into one.

use crate::dsp::Frame;
use std::io::Cursor;
use symphonia::core::codecs::audio::AudioDecoderOptions;
use symphonia::core::errors::Error;
use symphonia::core::formats::probe::Hint;
use symphonia::core::formats::{FormatOptions, TrackType};
use symphonia::core::io::MediaSourceStream;
use symphonia::core::meta::MetadataOptions;

pub struct Clip {
    pub frames: Vec<Frame>,
    pub rate: u32,
}

impl Clip {
    /// Reads any common kind of audio file. `None` when it is something else.
    pub fn decode(file: Vec<u8>) -> Option<Self> {
        let source = MediaSourceStream::new(Box::new(Cursor::new(file)), Default::default());
        let mut format = symphonia::default::get_probe()
            .probe(
                &Hint::new(),
                source,
                FormatOptions::default(),
                MetadataOptions::default(),
            )
            .ok()?;
        let track = format.default_track(TrackType::Audio)?;
        let id = track.id;
        let mut decoder = symphonia::default::get_codecs()
            .make_audio_decoder(
                track.codec_params.as_ref()?.audio()?,
                &AudioDecoderOptions::default(),
            )
            .ok()?;

        let mut clip = Self {
            frames: Vec::new(),
            rate: 0,
        };
        let mut samples: Vec<f32> = Vec::new();
        // A file that is cut short or damaged further on is still good up to there.
        while let Ok(Some(packet)) = format.next_packet() {
            if packet.track_id != id {
                continue;
            }
            let decoded = match decoder.decode(&packet) {
                Ok(decoded) => decoded,
                Err(Error::DecodeError(_) | Error::IoError(_)) => continue,
                Err(_) => break,
            };
            clip.rate = decoded.spec().rate();
            let channels = decoded.spec().channels().count().max(1);
            decoded.copy_to_vec_interleaved(&mut samples);
            let frames = samples.chunks_exact(channels);
            clip.frames
                .extend(frames.map(|f| [f[0], f[1.min(channels - 1)]]));
        }
        (!clip.frames.is_empty() && clip.rate > 0).then_some(clip)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn reads_a_wav_and_refuses_other_files() {
        let samples: [i16; 4] = [0, 16_384, -16_384, 0];
        let mut wav = b"RIFF".to_vec();
        wav.extend(44u32.to_le_bytes());
        wav.extend(b"WAVEfmt ");
        wav.extend(16u32.to_le_bytes());
        for value in [1u16, 1] {
            wav.extend(value.to_le_bytes());
        }
        for value in [8_000u32, 16_000] {
            wav.extend(value.to_le_bytes());
        }
        for value in [2u16, 16] {
            wav.extend(value.to_le_bytes());
        }
        wav.extend(b"data");
        wav.extend(8u32.to_le_bytes());
        wav.extend(samples.iter().flat_map(|s| s.to_le_bytes()));

        let clip = Clip::decode(wav).unwrap();
        assert_eq!(clip.rate, 8_000);
        assert_eq!(clip.frames, [[0.0; 2], [0.5; 2], [-0.5; 2], [0.0; 2]]);
        assert!(Clip::decode(vec![7; 5_000]).is_none());
    }
}
