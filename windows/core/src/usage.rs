use serde::Serialize;

/// One reading of memory, the page file and the system disk, in bytes.
#[derive(Clone, Copy, Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct SystemUsage {
    pub memory_used: i64,
    pub memory_total: i64,
    pub swap_used: i64,
    pub swap_total: i64,
    pub disk_free: i64,
    pub disk_total: i64,
}

/// A disk with a letter that is built in or plugged in for good. Sticks and network drives are left out.
#[derive(Clone, Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct Drive {
    /// "D:\\".
    pub path: std::path::PathBuf,
    /// The name the user gave it. Empty when it has none.
    pub label: String,
    pub free: i64,
    pub total: i64,
    /// Windows starts from it.
    pub is_system: bool,
}

/// The one Windows starts from first, then by letter. Can wake a sleeping disk, so do not ask every second.
#[cfg(windows)]
pub fn drives() -> Vec<Drive> {
    use windows::core::HSTRING;
    use windows::Win32::Storage::FileSystem::{GetDiskFreeSpaceExW, GetDriveTypeW, GetLogicalDrives, GetVolumeInformationW};
    /// DRIVE_FIXED
    const FIXED: u32 = 3;

    let system = std::env::var("SystemDrive").unwrap_or_else(|_| "C:".into()).to_uppercase();
    // SAFETY: takes nothing; every bit is a letter.
    let letters = unsafe { GetLogicalDrives() };
    let mut found: Vec<Drive> = (0..26u8).filter(|bit| letters & (1 << bit) != 0).filter_map(|bit| {
        let letter = format!("{}:", char::from(b'A' + bit));
        let root = HSTRING::from(format!("{letter}\\"));
        let (mut free, mut total, mut name) = (0u64, 0u64, [0u16; 261]);
        // SAFETY: every buffer outlives its call, and a drive that is gone or locked gives an error.
        unsafe {
            if GetDriveTypeW(&root) != FIXED { return None }
            GetDiskFreeSpaceExW(&root, Some(&mut free), Some(&mut total), None).ok()?;
            let _ = GetVolumeInformationW(&root, Some(&mut name), None, None, None, None);
        }
        let end = name.iter().position(|letter| *letter == 0).unwrap_or(name.len());
        Some(Drive { path: format!("{letter}\\").into(), label: String::from_utf16_lossy(&name[..end]), free: free as i64, total: total as i64, is_system: letter == system })
    }).filter(|drive| drive.total > 0).collect();
    found.sort_by_key(|drive| !drive.is_system);
    found
}

#[cfg(not(windows))]
pub fn drives() -> Vec<Drive> {
    use crate::linux;
    linux::disks(&linux::mounts().unwrap_or_default()).into_iter().filter_map(|mount| {
        let is_system = mount.place == std::path::Path::new("/");
        let is_stick = linux::block(&mount.source).and_then(|disk| linux::text(disk.join("removable"))).is_some_and(|answer| answer == "1");
        if is_stick && !is_system { return None }
        let (free, total) = linux::room(&mount.place).filter(|(_, total)| *total > 0)?;
        // The desktop names the folder after the disk.
        let label = if is_system { String::new() } else { mount.place.file_name().map(|name| name.to_string_lossy().into_owned()).unwrap_or_default() };
        Some(Drive { path: mount.place, label, free, total, is_system })
    }).collect()
}

/// Processor time since the PC started, all cores together. Two readings tell how busy it was in between.
#[derive(Clone, Copy, Debug, PartialEq, Serialize)]
pub struct CpuTicks { pub busy: u64, pub total: u64 }

#[cfg(windows)]
pub fn cpu() -> Option<CpuTicks> {
    use windows::Win32::Foundation::FILETIME;
    use windows::Win32::System::Threading::GetSystemTimes;

    let (mut idle, mut kernel, mut user) = (FILETIME::default(), FILETIME::default(), FILETIME::default());
    unsafe { GetSystemTimes(Some(&mut idle), Some(&mut kernel), Some(&mut user)) }.ok()?;
    let ticks = |time: FILETIME| u64::from(time.dwHighDateTime) << 32 | u64::from(time.dwLowDateTime);
    // Windows counts idle time as part of the kernel's.
    let total = ticks(kernel) + ticks(user);
    Some(CpuTicks { busy: total.saturating_sub(ticks(idle)), total })
}

#[cfg(not(windows))]
pub fn cpu() -> Option<CpuTicks> {
    crate::linux::processor_time(&std::fs::read_to_string("/proc/stat").ok()?).map(|(busy, total)| CpuTicks { busy, total })
}

#[cfg(windows)]
pub fn read() -> Option<SystemUsage> {
    use windows::core::HSTRING;
    use windows::Win32::Storage::FileSystem::GetDiskFreeSpaceExW;
    use windows::Win32::System::ProcessStatus::{EnumPageFilesW, ENUM_PAGE_FILE_INFORMATION};
    use windows::Win32::System::SystemInformation::{GetNativeSystemInfo, GlobalMemoryStatusEx, MEMORYSTATUSEX, SYSTEM_INFO};

    /// Adds up every page file: (pages in use, pages in total).
    unsafe extern "system" fn add(sum: *mut core::ffi::c_void, file: *mut ENUM_PAGE_FILE_INFORMATION, _: windows::core::PCWSTR) -> windows::core::BOOL {
        let (sum, file) = unsafe { (&mut *sum.cast::<(usize, usize)>(), &*file) };
        sum.0 += file.TotalInUse;
        sum.1 += file.TotalSize;
        true.into()
    }

    let mut memory = MEMORYSTATUSEX { dwLength: size_of::<MEMORYSTATUSEX>() as u32, ..Default::default() };
    let mut system = SYSTEM_INFO::default();
    let mut pages = (0usize, 0usize);
    let (mut free, mut total) = (0u64, 0u64);
    let drive = std::env::var("SystemDrive").unwrap_or_else(|_| "C:".into()) + "\\";
    unsafe {
        GlobalMemoryStatusEx(&mut memory).ok()?;
        GetNativeSystemInfo(&mut system);
        // Without a page file this fails, which means zero.
        let _ = EnumPageFilesW(Some(add), (&raw mut pages).cast());
        GetDiskFreeSpaceExW(&HSTRING::from(drive), Some(&mut free), Some(&mut total), None).ok()?;
    }
    let page = system.dwPageSize as i64;
    Some(SystemUsage {
        memory_used: (memory.ullTotalPhys - memory.ullAvailPhys) as i64,
        memory_total: memory.ullTotalPhys as i64,
        swap_used: pages.0 as i64 * page,
        swap_total: pages.1 as i64 * page,
        disk_free: free as i64,
        disk_total: total as i64,
    })
}

#[cfg(not(windows))]
pub fn read() -> Option<SystemUsage> {
    let memory = crate::linux::memory(&std::fs::read_to_string("/proc/meminfo").ok()?)?;
    let (disk_free, disk_total) = crate::linux::room(std::path::Path::new("/"))?;
    Some(SystemUsage {
        memory_used: memory.total - memory.available, memory_total: memory.total,
        swap_used: memory.swap_total - memory.swap_free, swap_total: memory.swap_total,
        disk_free, disk_total,
    })
}

#[cfg(all(test, any(windows, target_os = "linux")))]
mod tests {
    #[test]
    fn reads_this_computer() {
        let usage = super::read().unwrap();
        assert!(usage.memory_used > 0 && usage.memory_used < usage.memory_total);
        assert!(usage.disk_free > 0 && usage.disk_free < usage.disk_total);
        assert!(usage.swap_used <= usage.swap_total);
    }

    #[test]
    fn lists_the_disks_of_this_computer() {
        let drives = super::drives();
        assert!(drives[0].is_system && drives.iter().filter(|drive| drive.is_system).count() == 1, "{drives:?}");
        assert!(drives.iter().all(|drive| drive.path.is_absolute() && drive.free >= 0 && drive.free <= drive.total), "{drives:?}");
        assert_eq!(drives[0].total, super::read().unwrap().disk_total);
    }

    #[test]
    fn processor_time_only_grows() {
        let before = super::cpu().unwrap();
        std::thread::sleep(std::time::Duration::from_millis(200));
        let after = super::cpu().unwrap();
        assert!(before.busy <= before.total && after.total > before.total && after.busy >= before.busy);
        assert!(after.busy - before.busy <= after.total - before.total);
    }
}
