//! %LOCALAPPDATA%\Azeradioth\helper.log, restarted when it grows past 512 KB.

use std::fs::{self, OpenOptions};
use std::io::Write;
use std::path::PathBuf;

pub fn data_dir() -> PathBuf {
    let base = std::env::var_os("LOCALAPPDATA").map(PathBuf::from).unwrap_or_else(std::env::temp_dir);
    base.join("Azeradioth")
}

pub fn write(msg: &str) {
    let dir = data_dir();
    let _ = fs::create_dir_all(&dir);
    let path = dir.join("helper.log");
    let truncate = fs::metadata(&path).map(|m| m.len() > 512 * 1024).unwrap_or(false);
    let file = if truncate {
        OpenOptions::new().create(true).write(true).truncate(true).open(&path)
    } else {
        OpenOptions::new().create(true).append(true).open(&path)
    };
    if let Ok(mut f) = file {
        let t = crate::link::unix_now();
        let _ = writeln!(f, "{} {}\r", t, msg);
    }
}

#[macro_export]
macro_rules! log {
    ($($arg:tt)*) => { $crate::log::write(&format!($($arg)*)) };
}
