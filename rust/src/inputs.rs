//! The MIDI inputs we listen to.

use midir::{Ignore, MidiInput, MidiInputConnection};
use std::sync::Arc;

const CLIENT: &str = "Open BeatBox";

type Listener = Arc<dyn Fn(&[u8]) + Send + Sync>;

struct Connected {
    id: String,
    name: String,
    _connection: MidiInputConnection<()>,
}

pub struct Inputs {
    listener: Listener,
    connected: Vec<Connected>,
}

impl Inputs {
    pub fn new(listener: impl Fn(&[u8]) + Send + Sync + 'static) -> Self {
        Self {
            listener: Arc::new(listener),
            connected: Vec::new(),
        }
    }

    pub fn names(&self) -> Vec<String> {
        self.connected.iter().map(|c| c.name.clone()).collect()
    }

    /// Follow what is plugged in and out. Uses the BeatBox when it can be told apart by name,
    /// otherwise every input.
    pub fn refresh(&mut self) -> Result<(), String> {
        let scan = MidiInput::new(CLIENT).map_err(|e| e.to_string())?;
        let found: Vec<_> = scan
            .ports()
            .into_iter()
            .filter_map(|port| Some((port.id(), scan.port_name(&port).ok()?, port)))
            .collect();
        let wanted = choose(found, |(_, name, _)| name);

        self.connected
            .retain(|c| wanted.iter().any(|(id, ..)| *id == c.id));
        for (id, name, port) in wanted {
            if self.connected.iter().any(|c| c.id == id) {
                continue;
            }
            let mut input = MidiInput::new(CLIENT).map_err(|e| e.to_string())?;
            input.ignore(Ignore::All);
            let listener = self.listener.clone();
            let connection = input
                .connect(
                    &port,
                    "input",
                    move |_, packet, ()| messages(packet).for_each(|m| listener(m)),
                    (),
                )
                .map_err(|e| e.to_string())?;
            self.connected.push(Connected {
                id,
                name,
                _connection: connection,
            });
        }
        Ok(())
    }
}

/// Android can deliver many messages together, for example when the joystick moves on both axes.
fn messages(mut packet: &[u8]) -> impl Iterator<Item = &[u8]> {
    std::iter::from_fn(move || {
        // Skip what is not the beginning of a message.
        let start = packet.iter().position(|byte| byte & 0x80 != 0)?;
        let rest = &packet[start..];
        let length = match rest[0] {
            0xc0..=0xdf | 0xf1 | 0xf3 => 2,
            0xf4..=0xff => 1,
            _ => 3,
        };
        let (message, after) = rest.split_at(length.min(rest.len()));
        packet = after;
        Some(message)
    })
}

fn choose<T>(all: Vec<T>, name: impl Fn(&T) -> &String) -> Vec<T> {
    let is_box = |item: &T| {
        name(item)
            .to_lowercase()
            .replace(' ', "")
            .contains("beatbox")
    };
    if all.iter().any(is_box) {
        all.into_iter().filter(is_box).collect()
    } else {
        all
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn tells_messages_apart() {
        let packet = [0xb0, 73, 0, 0xb0, 74, 64, 0xf8, 0x90, 52, 127];
        let found: Vec<_> = messages(&packet).collect();
        assert_eq!(
            found,
            [
                &[0xb0, 73, 0][..],
                &[0xb0, 74, 64],
                &[0xf8],
                &[0x90, 52, 127]
            ]
        );
    }

    #[test]
    fn prefers_the_box() {
        let names = |list: &[&str]| list.iter().map(|n| n.to_string()).collect::<Vec<_>>();
        assert_eq!(
            choose(names(&["Piano", "Beat Box MIDI"]), |n| n),
            names(&["Beat Box MIDI"])
        );
        assert_eq!(
            choose(names(&["Piano", "Synth"]), |n| n),
            names(&["Piano", "Synth"])
        );
    }
}
