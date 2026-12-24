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
    None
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

/// Only Windows is measured; elsewhere the core is built to run its other tests.
#[cfg(not(windows))]
pub fn read() -> Option<SystemUsage> {
    None
}

#[cfg(all(test, windows))]
mod tests {
    #[test]
    fn reads_this_computer() {
        let usage = super::read().unwrap();
        assert!(usage.memory_used > 0 && usage.memory_used < usage.memory_total);
        assert!(usage.disk_free > 0 && usage.disk_free < usage.disk_total);
        assert!(usage.swap_used <= usage.swap_total);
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
