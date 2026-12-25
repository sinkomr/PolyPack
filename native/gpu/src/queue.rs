//! Turns at the GPU between processes. Batches of several clients that run at the same time slow
//! each other down in ways no pace measured on the way foretells, so that they were cut down to
//! nothing; one after the other each ends as fast as alone. A locked file says whose turn it is:
//! the system unlocks it when a process ends, however it does.

use std::fs::{File, TryLockError};
use std::path::PathBuf;
use std::sync::Mutex;
use std::time::{Duration, Instant};

const LOOK: Duration = Duration::from_millis(1);
/// After a turn, a process leaves the others this long to take theirs.
const LEAVE: Duration = Duration::from_millis(4);

pub struct Machine {
    /// None where the file cannot be made: the process then goes ahead without asking.
    file: Option<File>,
    left: Mutex<Option<Instant>>,
}

pub struct Held<'a>(&'a Machine);

impl Machine {
    pub fn open(device: &str) -> Machine {
        let name: String = device.chars().map(|c| if c.is_ascii_alphanumeric() { c } else { '-' }).collect();
        let folder = std::env::var_os("XDG_RUNTIME_DIR").map_or_else(std::env::temp_dir, PathBuf::from);
        Self::at(folder.join(format!("polypack-gpu-{name}.lock")))
    }

    fn at(path: PathBuf) -> Machine {
        Machine { file: File::options().create(true).truncate(false).write(true).open(path).ok(), left: Mutex::new(None) }
    }

    /// None when `stop` answered true before the turn came. One thread of a process waits at a time.
    pub fn wait(&self, stop: &dyn Fn() -> bool) -> Option<Held<'_>> {
        let left = self.left.lock().ok().and_then(|l| *l);
        if let (Some(_), Some(rest)) = (&self.file, left.and_then(|l| LEAVE.checked_sub(l.elapsed()))) {
            std::thread::sleep(rest);
        }
        while let Some(Err(TryLockError::WouldBlock)) = self.file.as_ref().map(File::try_lock) {
            if stop() {
                return None;
            }
            std::thread::sleep(LOOK);
        }
        Some(Held(self))
    }
}

impl Drop for Held<'_> {
    fn drop(&mut self) {
        if let Some(f) = &self.0.file {
            let _ = f.unlock();
        }
        if let Ok(mut l) = self.0.left.lock() {
            *l = Some(Instant::now());
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn two_processes_take_turns() {
        let path = std::env::temp_dir().join(format!("polypack-gpu-test-{}.lock", std::process::id()));
        // two openings of a file lock each other out as two processes do
        let (a, b) = (Machine::at(path.clone()), Machine::at(path.clone()));
        let held = a.wait(&|| false).unwrap();
        let t = Instant::now();
        assert!(b.wait(&|| t.elapsed() > Duration::from_millis(20)).is_none());
        drop(held);
        let held = b.wait(&|| false).unwrap();
        assert!(a.wait(&|| true).is_none());
        drop(held);
        // b's thread, which looks all the time, gets a turn between two of a's
        let got = std::thread::scope(|s| {
            let h = a.wait(&|| false).unwrap();
            let other = s.spawn(|| b.wait(&|| false).map(|_| Instant::now()));
            std::thread::sleep(Duration::from_millis(20));
            drop(h);
            let _again = a.wait(&|| false).unwrap();
            other.join().unwrap().unwrap() < Instant::now()
        });
        assert!(got);
        // without a file nobody waits
        assert!(Machine::at(path.join("none")).wait(&|| true).is_some());
        let _ = std::fs::remove_file(path);
    }
}
