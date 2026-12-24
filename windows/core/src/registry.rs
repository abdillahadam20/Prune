//! Reading the Windows registry. There is nothing here that could write to it.

#[derive(Clone, Copy, Debug, PartialEq)]
pub enum Hive {
    User,
    /// Installed for everyone, 64-bit.
    Pc64,
    /// Installed for everyone, 32-bit. Windows keeps these in a list of their own.
    Pc32,
}

#[cfg(windows)]
pub struct Key(windows::Win32::System::Registry::HKEY);

#[cfg(windows)]
impl Drop for Key {
    fn drop(&mut self) {
        // SAFETY: the handle was opened below and is closed only here.
        let _ = unsafe { windows::Win32::System::Registry::RegCloseKey(self.0) };
    }
}

#[cfg(windows)]
impl Key {
    pub fn open(hive: Hive, path: &str) -> Option<Key> {
        use windows::Win32::System::Registry::{RegOpenKeyExW, HKEY, HKEY_CURRENT_USER, HKEY_LOCAL_MACHINE, KEY_READ, KEY_WOW64_32KEY, KEY_WOW64_64KEY};
        let (root, view) = match hive {
            Hive::User => (HKEY_CURRENT_USER, KEY_READ),
            Hive::Pc64 => (HKEY_LOCAL_MACHINE, KEY_READ | KEY_WOW64_64KEY),
            Hive::Pc32 => (HKEY_LOCAL_MACHINE, KEY_READ | KEY_WOW64_32KEY),
        };
        let mut key = HKEY::default();
        // SAFETY: the path and `key` outlive the call.
        unsafe { RegOpenKeyExW(root, &windows::core::HSTRING::from(path), None, view, &mut key) }.ok().ok()?;
        Some(Key(key))
    }

    /// The names of the keys directly inside.
    pub fn children(&self) -> Vec<String> {
        use windows::Win32::System::Registry::RegEnumKeyExW;
        let mut names = vec![];
        // No key name is longer than 255 letters.
        let mut name = [0u16; 256];
        for index in 0.. {
            let mut length = name.len() as u32;
            // SAFETY: `length` says how much room `name` has.
            let answer = unsafe { RegEnumKeyExW(self.0, index, Some(windows::core::PWSTR(name.as_mut_ptr())), &mut length, None, None, None, None) };
            if answer.is_err() { break }
            names.push(String::from_utf16_lossy(&name[..length as usize]));
        }
        names
    }

    /// A text, with names such as %ProgramFiles% already filled in. None when it is missing or empty.
    pub fn text(&self, name: &str) -> Option<String> {
        use windows::Win32::System::Registry::{RegGetValueW, RRF_RT_REG_SZ};
        let name = windows::core::HSTRING::from(name);
        let mut size = 0u32;
        // SAFETY: first asks for the size, then hands over a buffer of that size in bytes.
        let text = unsafe {
            RegGetValueW(self.0, windows::core::PCWSTR::null(), &name, RRF_RT_REG_SZ, None, None, Some(&mut size)).ok().ok()?;
            // Filled-in names can make the text longer than the first answer says.
            size += 1024;
            let mut text = vec![0u16; size as usize / 2 + 1];
            RegGetValueW(self.0, windows::core::PCWSTR::null(), &name, RRF_RT_REG_SZ, None, Some(text.as_mut_ptr().cast()), Some(&mut size)).ok().ok()?;
            text
        };
        let text = String::from_utf16_lossy(&text[..text.iter().position(|letter| *letter == 0).unwrap_or(text.len())]).trim().to_string();
        (!text.is_empty()).then_some(text)
    }

    pub fn number(&self, name: &str) -> Option<u32> {
        use windows::Win32::System::Registry::{RegGetValueW, RRF_RT_REG_DWORD};
        let (mut number, mut size) = (0u32, 4u32);
        // SAFETY: `number` is as big as `size` says.
        unsafe { RegGetValueW(self.0, windows::core::PCWSTR::null(), &windows::core::HSTRING::from(name), RRF_RT_REG_DWORD, None, Some((&raw mut number).cast()), Some(&mut size)) }.ok().ok()?;
        Some(number)
    }

    /// The names of the values, whatever is in them.
    pub fn names(&self) -> Vec<String> {
        use windows::Win32::System::Registry::RegEnumValueW;
        let mut names = vec![];
        let mut name = vec![0u16; 16_384];
        for index in 0.. {
            let mut length = name.len() as u32;
            // SAFETY: `length` says how much room there is, and the contents are not asked for.
            if unsafe { RegEnumValueW(self.0, index, Some(windows::core::PWSTR(name.as_mut_ptr())), &mut length, None, None, None, None) }.is_err() { break }
            names.push(String::from_utf16_lossy(&name[..length as usize]));
        }
        names
    }

    /// Every value with its bytes, as long as it is small.
    pub fn values(&self) -> Vec<(String, Vec<u8>)> {
        use windows::Win32::Foundation::{ERROR_MORE_DATA, ERROR_SUCCESS};
        use windows::Win32::System::Registry::RegEnumValueW;
        let mut values = vec![];
        let mut name = vec![0u16; 16_384];
        for index in 0.. {
            let mut length = name.len() as u32;
            let mut bytes = [0u8; 256];
            let mut size = bytes.len() as u32;
            // SAFETY: `length` and `size` say how much room there is.
            let answer = unsafe { RegEnumValueW(self.0, index, Some(windows::core::PWSTR(name.as_mut_ptr())), &mut length, None, None, Some(bytes.as_mut_ptr()), Some(&mut size)) };
            if answer == ERROR_MORE_DATA { continue }
            if answer != ERROR_SUCCESS { break }
            values.push((String::from_utf16_lossy(&name[..length as usize]), bytes[..size as usize].to_vec()));
        }
        values
    }
}

// Elsewhere there is no registry; the core is built there to run its other tests.
#[cfg(not(windows))]
pub struct Key;
#[cfg(not(windows))]
impl Key {
    pub fn open(_: Hive, _: &str) -> Option<Key> { None }
    pub fn children(&self) -> Vec<String> { vec![] }
    pub fn text(&self, _: &str) -> Option<String> { None }
    pub fn number(&self, _: &str) -> Option<u32> { None }
    pub fn names(&self) -> Vec<String> { vec![] }
    pub fn values(&self) -> Vec<(String, Vec<u8>)> { vec![] }
}
