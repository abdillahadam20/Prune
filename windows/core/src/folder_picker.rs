//! The system's own window for choosing folders.

use std::path::PathBuf;

/// Waits for the user. Empty when they cancel, None when the window did not open.
#[cfg(windows)]
pub fn pick(title: &str, button: &str) -> Option<Vec<PathBuf>> {
    let (title, button) = (title.to_string(), button.to_string());
    // The window needs a thread of its own that is set up for it.
    std::thread::spawn(move || on_windows::pick(&title, &button)).join().ok()?
}

/// The desktop's own window, through the small tool that GNOME or KDE brings along. Empty when the user cancels.
#[cfg(target_os = "linux")]
pub fn pick(title: &str, _: &str) -> Option<Vec<PathBuf>> {
    let ask = |program: &str, words: &[&str]| crate::shell::command(&crate::desktop::in_path(program)?.to_string_lossy()).args(words).output().ok();
    let title = format!("--title={title}");
    let answer = ask("zenity", &["--file-selection", "--directory", "--multiple", "--separator=\n", &title])
        .or_else(|| ask("kdialog", &[&title, "--multiple", "--separate-output", "--getexistingdirectory"]))?;
    // 1 stands for "cancelled".
    if !answer.status.success() { return (answer.status.code() == Some(1)).then(Vec::new) }
    Some(String::from_utf8_lossy(&answer.stdout).lines().map(PathBuf::from).filter(|path| path.is_absolute() && path.is_dir()).collect())
}

/// For trying the app on a Mac.
#[cfg(not(any(windows, target_os = "linux")))]
pub fn pick(_: &str, _: &str) -> Option<Vec<PathBuf>> { Some(vec![]) }

#[cfg(windows)]
mod on_windows {
    use super::PathBuf;
    use windows::core::HSTRING;
    use windows::Win32::Foundation::{ERROR_CANCELLED, HWND};
    use windows::Win32::System::Com::{CoCreateInstance, CoInitializeEx, CoTaskMemFree, CoUninitialize, CLSCTX_INPROC_SERVER, COINIT_APARTMENTTHREADED};
    use windows::Win32::UI::Shell::{FileOpenDialog, IFileOpenDialog, FOS_ALLOWMULTISELECT, FOS_FORCEFILESYSTEM, FOS_PATHMUSTEXIST, FOS_PICKFOLDERS, SIGDN_FILESYSPATH};
    use windows::Win32::UI::WindowsAndMessaging::{GetForegroundWindow, GetWindowThreadProcessId};

    pub fn pick(title: &str, button: &str) -> Option<Vec<PathBuf>> {
        // SAFETY: undone below on this same thread, after everything made in between is gone.
        unsafe { CoInitializeEx(None, COINIT_APARTMENTTHREADED) }.ok().ok()?;
        let picked = ask(title, button);
        unsafe { CoUninitialize() };
        match picked {
            Ok(folders) => Some(folders),
            Err(error) if error.code() == ERROR_CANCELLED.to_hresult() => Some(vec![]),
            Err(_) => None,
        }
    }

    fn ask(title: &str, button: &str) -> windows::core::Result<Vec<PathBuf>> {
        // SAFETY: plain calls on objects that live until the end of this function.
        unsafe {
            let dialog: IFileOpenDialog = CoCreateInstance(&FileOpenDialog, None, CLSCTX_INPROC_SERVER)?;
            dialog.SetOptions(dialog.GetOptions()? | FOS_PICKFOLDERS | FOS_ALLOWMULTISELECT | FOS_FORCEFILESYSTEM | FOS_PATHMUSTEXIST)?;
            dialog.SetTitle(&HSTRING::from(title))?;
            dialog.SetOkButtonLabel(&HSTRING::from(button))?;
            dialog.Show(own_window())?;
            let items = dialog.GetResults()?;
            let mut folders = vec![];
            for index in 0..items.GetCount()? {
                let text = items.GetItemAt(index)?.GetDisplayName(SIGDN_FILESYSPATH)?;
                let path = text.to_string();
                CoTaskMemFree(Some(text.0 as *const _));
                if let Ok(path) = path { folders.push(path.into()) }
            }
            Ok(folders)
        }
    }

    /// Prune's window, just clicked and so in front. It waits until the folder window closes.
    fn own_window() -> Option<HWND> {
        let mut pid = 0;
        // SAFETY: only asks about a window.
        let window = unsafe { GetForegroundWindow() };
        unsafe { GetWindowThreadProcessId(window, Some(&mut pid)) };
        (pid == std::process::id()).then_some(window)
    }
}
