//! The picture an app shows in Windows, read out of its own files. Only reads; nothing is started.

use std::path::{Path, PathBuf};

/// Pixels on each side. Sharp up to the largest place it is shown, on a dense screen.
pub const SIDE: usize = 64;

/// Where an icon lies: a file, and which of the icons in it.
#[derive(Clone, Debug, PartialEq)]
pub struct IconSource { pub file: PathBuf, pub index: i32 }

impl IconSource {
    pub fn of_program(program: &Path) -> Option<Self> { Self::on_this_pc(&program.to_string_lossy(), 0) }

    /// Reads `"C:\App\app.exe",0`, the way installers write it down.
    pub fn parse(text: &str) -> Option<Self> {
        let text = text.trim();
        let (file, index) = match text.rsplit_once(',') {
            Some((file, index)) => match index.trim().parse() { Ok(index) => (file, index), Err(_) => (text, 0) },
            None => (text, 0),
        };
        Self::on_this_pc(file.trim().trim_matches('"').trim(), index)
    }

    /// Only a full path on a drive. A path such as `\\server\icon.ico` would make Windows sign in to that server.
    fn on_this_pc(file: &str, index: i32) -> Option<Self> {
        let is_on_drive = matches!(file.as_bytes(), [letter, b':', b'\\' | b'/', ..] if letter.is_ascii_alphabetic());
        is_on_drive.then(|| Self { file: file.into(), index })
    }
}

/// `SIDE` by `SIDE` pixels from the top left: red, green, blue and how solid. None when the file has no such icon.
#[cfg(windows)]
pub fn read(source: &IconSource) -> Option<Vec<u8>> {
    use std::os::windows::ffi::OsStrExt;
    use windows::Win32::Graphics::Gdi::{CreateCompatibleDC, DeleteDC, DeleteObject};
    use windows::Win32::UI::WindowsAndMessaging::{DestroyIcon, GetIconInfo, PrivateExtractIconsW, HICON, ICONINFO};
    let mut file = [0u16; 260];
    let name: Vec<u16> = source.file.as_os_str().encode_wide().collect();
    // One place stays zero, which ends the text.
    if name.len() >= file.len() { return None }
    file[..name.len()].copy_from_slice(&name);
    let mut icons = [HICON::default()];
    // SAFETY: the name ends with a zero, and everything Windows hands out here is given back exactly once below.
    unsafe {
        let count = PrivateExtractIconsW(&file, source.index, SIDE as i32, SIDE as i32, Some(&mut icons), None, 0);
        if count == 0 || count == u32::MAX || icons[0].is_invalid() { return None }
        let mut info = ICONINFO::default();
        let has_info = GetIconInfo(icons[0], &mut info).is_ok();
        let mut found = None;
        if has_info {
            let screen = CreateCompatibleDC(None);
            if !info.hbmColor.is_invalid() { found = solid(pixels(screen, info.hbmColor), || pixels(screen, info.hbmMask)) }
            let _ = DeleteDC(screen);
            let _ = DeleteObject(info.hbmColor.into());
            let _ = DeleteObject(info.hbmMask.into());
        }
        let _ = DestroyIcon(icons[0]);
        found
    }
}
/// The picture file itself, PNG or SVG, which the window can draw. An icon is small; anything bigger is not one.
#[cfg(not(windows))]
pub fn read(source: &IconSource) -> Option<Vec<u8>> {
    const BIGGEST: u64 = 1_000_000;
    std::fs::metadata(&source.file).ok().filter(|meta| meta.is_file() && meta.len() <= BIGGEST)?;
    std::fs::read(&source.file).ok()
}

/// Windows keeps blue first. Icons from before Windows XP do not say how solid a pixel is; their mask does.
#[cfg_attr(not(windows), allow(dead_code))]
fn solid(color: Option<Vec<u8>>, mask: impl FnOnce() -> Option<Vec<u8>>) -> Option<Vec<u8>> {
    let mut color = color?;
    if color.as_chunks::<4>().0.iter().all(|pixel| pixel[3] == 0) {
        for (pixel, mask) in color.as_chunks_mut::<4>().0.iter_mut().zip(mask()?.as_chunks::<4>().0) { pixel[3] = if mask[0] == 0 { 255 } else { 0 } }
    }
    for pixel in color.as_chunks_mut::<4>().0 { pixel.swap(0, 2) }
    Some(color)
}

#[cfg(windows)]
fn pixels(screen: windows::Win32::Graphics::Gdi::HDC, bitmap: windows::Win32::Graphics::Gdi::HBITMAP) -> Option<Vec<u8>> {
    use windows::Win32::Graphics::Gdi::{GetDIBits, BITMAPINFO, BITMAPINFOHEADER, BI_RGB, DIB_RGB_COLORS};
    let mut info = BITMAPINFO {
        bmiHeader: BITMAPINFOHEADER {
            biSize: size_of::<BITMAPINFOHEADER>() as u32,
            biWidth: SIDE as i32,
            // Below zero means from the top down.
            biHeight: -(SIDE as i32),
            biPlanes: 1, biBitCount: 32, biCompression: BI_RGB.0, ..Default::default()
        },
        ..Default::default()
    };
    let mut pixels = vec![0u8; SIDE * SIDE * 4];
    // SAFETY: the buffer holds exactly the lines, the width and the 32 bits a pixel that `info` asks for.
    let lines = unsafe { GetDIBits(screen, bitmap, 0, SIDE as u32, Some(pixels.as_mut_ptr().cast()), &mut info, DIB_RGB_COLORS) };
    (lines == SIDE as i32).then_some(pixels)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn reads_what_installers_write_down() {
        let source = |file: &str, index| Some(IconSource { file: file.into(), index });
        assert_eq!(IconSource::parse(r#""C:\My App\app.exe",0"#), source(r"C:\My App\app.exe", 0));
        assert_eq!(IconSource::parse(r"C:\App\app.exe,-101"), source(r"C:\App\app.exe", -101));
        assert_eq!(IconSource::parse(r"C:\App\one, two.ico"), source(r"C:\App\one, two.ico", 0));
    }

    #[test]
    fn stays_on_this_pc() {
        for text in [r"\\server\share\app.ico", "//server/app.ico", r"\\?\UNC\server\app.ico", "app.exe,0", r"C:app.exe", "", ","] { assert_eq!(IconSource::parse(text), None, "{text}") }
    }

    #[test]
    fn an_old_icon_takes_its_shape_from_the_mask() {
        assert_eq!(solid(Some(vec![1, 2, 3, 0, 4, 5, 6, 0]), || Some(vec![0, 0, 0, 0, 255, 255, 255, 0])), Some(vec![3, 2, 1, 255, 6, 5, 4, 0]));
        assert_eq!(solid(Some(vec![1, 2, 3, 0, 4, 5, 6, 9]), || None), Some(vec![3, 2, 1, 0, 6, 5, 4, 9]));
    }

    #[cfg(windows)]
    #[test]
    fn reads_the_icon_of_a_real_program() {
        let windows = PathBuf::from(std::env::var_os("SystemRoot").unwrap());
        let icon = read(&IconSource::of_program(&windows.join("explorer.exe")).unwrap()).unwrap();
        assert_eq!(icon.len(), SIDE * SIDE * 4);
        assert!(icon.as_chunks::<4>().0.iter().any(|pixel| pixel[3] == 255) && icon.as_chunks::<4>().0.iter().any(|pixel| pixel[3] == 0));
        assert_eq!(read(&IconSource { file: windows.join("not here.exe"), index: 0 }), None);
    }
}
