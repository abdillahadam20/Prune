#![allow(dead_code)]

use std::path::PathBuf;
use std::process::Command;
use std::sync::atomic::{AtomicU32, Ordering};

/// A folder of its own for each test, gone afterwards.
pub struct Sandbox(pub PathBuf);

impl Sandbox {
    pub fn new() -> Sandbox {
        static NEXT: AtomicU32 = AtomicU32::new(0);
        let root = std::env::temp_dir().join(format!("prune-test-{}-{}", std::process::id(), NEXT.fetch_add(1, Ordering::Relaxed)));
        std::fs::create_dir_all(&root).unwrap();
        Sandbox(root)
    }

    pub fn write(&self, path: &str, text: &str) {
        let path = self.0.join(path);
        std::fs::create_dir_all(path.parent().unwrap()).unwrap();
        std::fs::write(path, text).unwrap();
    }

    pub fn git(&self, folder: &str, arguments: &[&str]) {
        let identity = ["-c", "user.name=Test", "-c", "user.email=test@example.com", "-c", "commit.gpgsign=false", "-c", "core.autocrlf=false",
                        "-c", "maintenance.auto=false", "-c", "gc.auto=0"];
        let output = Command::new("git").args(identity).args(arguments).current_dir(self.0.join(folder)).output().unwrap();
        assert!(output.status.success(), "{arguments:?}: {}", String::from_utf8_lossy(&output.stderr));
    }

    /// A repo with one commit, and a worktree next to it on its own branch.
    pub fn repo(&self) -> PathBuf {
        std::fs::create_dir_all(self.0.join("app")).unwrap();
        self.git("app", &["init", "-q", "-b", "main"]);
        self.write("app/.gitignore", ".env\nnode_modules\n");
        self.git("app", &["add", "."]);
        self.git("app", &["commit", "-qm", "first"]);
        self.git("app", &["worktree", "add", "-q", "-b", "fix", "../fix"]);
        self.0.join("app")
    }

    pub fn commit(&self, folder: &str, file: &str) {
        self.write(&format!("{folder}/{file}"), file);
        self.git(folder, &["add", "."]);
        self.git(folder, &["commit", "-qm", file]);
    }
}

impl Drop for Sandbox {
    fn drop(&mut self) { let _ = std::fs::remove_dir_all(&self.0); }
}
