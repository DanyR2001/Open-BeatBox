//! Names and kinds of the audio devices, to show in a list.

use cpal::traits::DeviceTrait;
use cpal::{Device, DeviceType, InterfaceType};
use serde::Serialize;

#[derive(Debug, Clone, PartialEq, Serialize)]
pub struct DeviceInfo {
    pub id: String,
    pub name: String,
    pub kind: DeviceKind,
}

#[derive(Debug, Clone, Copy, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub enum DeviceKind {
    BuiltIn,
    Headphones,
    Usb,
    Bluetooth,
    Hdmi,
    Other,
}

pub fn kind_of(device: &Device) -> Option<(String, DeviceKind)> {
    let about = device.description().ok()?;
    let kind = match (about.interface_type(), about.device_type()) {
        (InterfaceType::Usb, _) => DeviceKind::Usb,
        (InterfaceType::Bluetooth, _) => DeviceKind::Bluetooth,
        (InterfaceType::Hdmi, _) => DeviceKind::Hdmi,
        (_, DeviceType::Headphones | DeviceType::Headset) => DeviceKind::Headphones,
        (InterfaceType::BuiltIn, DeviceType::Speaker | DeviceType::Microphone) => {
            DeviceKind::BuiltIn
        }
        _ => DeviceKind::Other,
    };
    Some((about.name().to_owned(), kind))
}

pub fn describe(devices: impl Iterator<Item = Device>) -> Vec<DeviceInfo> {
    let mut found: Vec<DeviceInfo> = Vec::new();
    for device in devices {
        let (Ok(id), Some((name, kind))) = (device.id(), kind_of(&device)) else {
            continue;
        };
        // Android also lists the ways to phone calls and to other apps, which are no use here, and
        // the same speaker more than once.
        let useless = cfg!(target_os = "android")
            && (kind == DeviceKind::Other
                || kind == DeviceKind::BuiltIn && found.iter().any(|d| d.kind == kind));
        if !useless {
            found.push(DeviceInfo {
                id: id.to_string(),
                name,
                kind,
            });
        }
    }
    found
}
