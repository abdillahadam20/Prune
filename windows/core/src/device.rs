//! What this PC is, and how its disks are doing. Only reads, without administrator rights.
//! No serial number and nothing about the network: Prune does not need them.

use crate::registry::{Hive, Key};
use crate::shell::command;
use serde::{Deserialize, Serialize};
use std::path::PathBuf;

#[derive(Clone, Debug, Default, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct Device {
    /// "Micro-Star International Vector 16". None when its maker did not fill it in.
    pub model: Option<String>,
    pub processor: Option<String>,
    pub threads: usize,
    pub graphics: Vec<String>,
    /// "Windows 11 Home 25H2".
    pub system: Option<String>,
}

pub fn read() -> Device {
    let bios = Key::open(Hive::Pc64, r"HARDWARE\DESCRIPTION\System\BIOS");
    let of_bios = |name: &str| bios.as_ref().and_then(|key| key.text(name)).filter(|text| is_filled_in(text));
    let system = Key::open(Hive::Pc64, r"SOFTWARE\Microsoft\Windows NT\CurrentVersion");
    let of_system = |name: &str| system.as_ref().and_then(|key| key.text(name));
    Device {
        model: model(of_bios("SystemManufacturer"), of_bios("SystemProductName")),
        processor: Key::open(Hive::Pc64, r"HARDWARE\DESCRIPTION\System\CentralProcessor\0").and_then(|key| key.text("ProcessorNameString")).map(|name| tidy(&name)),
        threads: std::thread::available_parallelism().map_or(0, |count| count.get()),
        graphics: graphics(),
        system: of_system("ProductName").map(|name| edition(&name, of_system("CurrentBuildNumber").and_then(|build| build.parse().ok()), of_system("DisplayVersion").as_deref())),
    }
}

/// Makers of loose parts leave these texts in.
fn is_filled_in(text: &str) -> bool {
    !["to be filled", "system manufacturer", "system product name", "default string", "not applicable", "o.e.m."].iter().any(|empty| text.to_lowercase().contains(empty))
}

fn model(maker: Option<String>, name: Option<String>) -> Option<String> {
    match (maker, name) {
        (Some(maker), Some(name)) if name.to_lowercase().starts_with(&maker.to_lowercase()) => Some(name),
        (Some(maker), Some(name)) => {
            let short = [" Co., Ltd.", " Co., Ltd", ", Inc.", " Inc.", " Corporation", " Corp."].iter().find_map(|end| maker.strip_suffix(end)).unwrap_or(&maker);
            Some(format!("{short} {name}"))
        }
        (maker, name) => name.or(maker),
    }
}

/// "Intel(R) Core(TM) i7-1165G7 CPU @ 2.80GHz" without the marks and double spaces.
fn tidy(name: &str) -> String { name.replace("(R)", "").replace("(TM)", "").replace(" CPU", "").split_whitespace().collect::<Vec<_>>().join(" ") }

/// Windows 11 still calls itself 10 here; its build number does not.
fn edition(name: &str, build: Option<u32>, version: Option<&str>) -> String {
    let name = if build.is_some_and(|build| build >= 22_000) { name.replace("Windows 10", "Windows 11") } else { name.to_string() };
    version.map_or(name.clone(), |version| format!("{name} {version}"))
}

fn graphics() -> Vec<String> {
    const CARDS: &str = r"SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}";
    let mut found: Vec<String> = vec![];
    for number in 0..10 {
        let name = Key::open(Hive::Pc64, &format!("{CARDS}\\{number:04}")).and_then(|key| key.text("DriverDesc")).map(|name| tidy(&name));
        let Some(name) = name.filter(|name| !name.contains("Basic") && !name.contains("Remote") && !name.contains("Virtual")) else { continue };
        if !found.contains(&name) { found.push(name) }
    }
    found
}

#[derive(Clone, Copy, Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub enum Health { Good, Warning, Bad }

/// One disk with a letter. What Windows does not tell stays None.
#[derive(Clone, Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct DiskState {
    /// "D:\\".
    pub path: PathBuf,
    /// "SSD" or "HDD".
    pub kind: Option<&'static str>,
    pub health: Option<Health>,
    pub celsius: Option<i32>,
}

/// Takes a second or two, because Windows' own disk tool is asked.
pub fn disks(letters: &[PathBuf]) -> Vec<DiskState> {
    let known = told();
    letters.iter().map(|path| {
        let number = disk_number(path);
        let disk = number.and_then(|number| known.iter().find(|disk| disk.device_id == number.to_string()));
        DiskState {
            path: path.clone(), celsius: number.and_then(celsius),
            kind: disk.and_then(|disk| match disk.media_type.as_str() { "SSD" => Some("SSD"), "HDD" => Some("HDD"), _ => None }),
            health: disk.and_then(|disk| match disk.health_status.as_str() { "Healthy" => Some(Health::Good), "Warning" => Some(Health::Warning), "Unhealthy" => Some(Health::Bad), _ => None }),
        }
    }).collect()
}

#[derive(Debug, Deserialize)]
#[serde(rename_all = "PascalCase")]
struct Told { device_id: String, media_type: String, health_status: String }

fn told() -> Vec<Told> {
    if !cfg!(windows) { return vec![] }
    // The full path, so no other program of that name can step in.
    let shell = PathBuf::from(std::env::var_os("SystemRoot").unwrap_or_else(|| "C:\\Windows".into())).join(r"System32\WindowsPowerShell\v1.0\powershell.exe");
    // As text, because the numbers behind these words differ between versions of Windows.
    let script = "@(Get-PhysicalDisk | ForEach-Object { [pscustomobject]@{ DeviceId = \"$($_.DeviceId)\"; MediaType = \"$($_.MediaType)\"; HealthStatus = \"$($_.HealthStatus)\" } }) | ConvertTo-Json -Compress";
    command(&shell.to_string_lossy()).args(["-NoProfile", "-NonInteractive", "-Command", script]).output().map(|output| parse(&String::from_utf8_lossy(&output.stdout))).unwrap_or_default()
}

/// A list, or a single one when there is only one disk.
fn parse(text: &str) -> Vec<Told> {
    serde_json::from_str::<Vec<Told>>(text.trim()).or_else(|_| serde_json::from_str::<Told>(text.trim()).map(|one| vec![one])).unwrap_or_default()
}

/// Opens a disk only to ask about it: access 0 reads none of its contents and needs no administrator.
#[cfg(windows)]
fn ask<Question, Answer: Default>(disk: &str, code: u32, question: Option<&Question>) -> Option<Answer> {
    use windows::core::HSTRING;
    use windows::Win32::Foundation::CloseHandle;
    use windows::Win32::Storage::FileSystem::{CreateFileW, FILE_FLAGS_AND_ATTRIBUTES, FILE_SHARE_READ, FILE_SHARE_WRITE, OPEN_EXISTING};
    use windows::Win32::System::IO::DeviceIoControl;
    let (mut answer, mut length) = (Answer::default(), 0u32);
    // SAFETY: both buffers outlive the call and are as big as it is told, and the handle is closed only here.
    unsafe {
        let handle = CreateFileW(&HSTRING::from(disk), 0, FILE_SHARE_READ | FILE_SHARE_WRITE, None, OPEN_EXISTING, FILE_FLAGS_AND_ATTRIBUTES(0), None).ok()?;
        let asked = DeviceIoControl(handle, code, question.map(|question| std::ptr::from_ref(question).cast()), question.map_or(0, |_| size_of::<Question>() as u32),
                                    Some((&raw mut answer).cast()), size_of::<Answer>() as u32, Some(&mut length), None);
        let _ = CloseHandle(handle);
        asked.ok()?;
    }
    (length > 0).then_some(answer)
}

/// Which disk the letter lies on. One disk can hold more letters.
#[cfg(windows)]
fn disk_number(path: &std::path::Path) -> Option<u32> {
    use windows::Win32::System::Ioctl::{IOCTL_STORAGE_GET_DEVICE_NUMBER, STORAGE_DEVICE_NUMBER};
    let letter = path.to_string_lossy().trim_end_matches('\\').to_string();
    ask::<(), STORAGE_DEVICE_NUMBER>(&format!(r"\\.\{letter}"), IOCTL_STORAGE_GET_DEVICE_NUMBER, None).map(|found| found.DeviceNumber)
}

#[cfg(windows)]
fn celsius(number: u32) -> Option<i32> {
    use windows::Win32::System::Ioctl::{StorageDeviceTemperatureProperty, IOCTL_STORAGE_QUERY_PROPERTY, STORAGE_PROPERTY_QUERY, STORAGE_TEMPERATURE_DATA_DESCRIPTOR, STORAGE_TEMPERATURE_INFO};
    /// A disk can have more sensors, and refuses an answer that has no room for them.
    #[repr(C)]
    #[derive(Default)]
    struct Answer { first: STORAGE_TEMPERATURE_DATA_DESCRIPTOR, more: [STORAGE_TEMPERATURE_INFO; 15] }
    let question = STORAGE_PROPERTY_QUERY { PropertyId: StorageDeviceTemperatureProperty, ..Default::default() };
    let answer = ask::<_, Answer>(&format!(r"\\.\PhysicalDrive{number}"), IOCTL_STORAGE_QUERY_PROPERTY, Some(&question))?.first;
    // A disk without a sensor answers with zero or the lowest number there is.
    (answer.InfoCount > 0).then(|| i32::from(answer.TemperatureInfo[0].Temperature)).filter(|celsius| (1..=120).contains(celsius))
}

#[cfg(not(windows))]
fn disk_number(_: &std::path::Path) -> Option<u32> { None }
#[cfg(not(windows))]
fn celsius(_: u32) -> Option<i32> { None }

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn names_a_pc_the_way_people_do() {
        let some = |text: &str| Some(text.to_string());
        assert_eq!(model(some("Micro-Star International Co., Ltd."), some("Vector 16")), some("Micro-Star International Vector 16"));
        assert_eq!(model(some("HP"), some("HP Laptop 14")), some("HP Laptop 14"));
        assert_eq!(model(None, None), None);
        assert!(!is_filled_in("To Be Filled By O.E.M.") && is_filled_in("Vector 16"));
        assert_eq!(tidy("Intel(R) Core(TM) i7-1165G7 CPU  @ 2.80GHz"), "Intel Core i7-1165G7 @ 2.80GHz");
        assert_eq!(edition("Windows 10 Home", Some(26_100), Some("25H2")), "Windows 11 Home 25H2");
        assert_eq!(edition("Windows 10 Pro", Some(19_045), None), "Windows 10 Pro");
    }

    #[test]
    fn reads_one_disk_or_more() {
        let one = r#"{"DeviceId":"0","MediaType":"SSD","HealthStatus":"Healthy"}"#;
        assert_eq!(parse(one).len(), 1);
        assert_eq!(parse(&format!("[{one},{one}]\r\n")).len(), 2);
        assert!(parse("").is_empty() && parse("Get-PhysicalDisk : not found").is_empty());
    }

    #[cfg(windows)]
    #[test]
    fn knows_this_computer() {
        let device = read();
        assert!(device.system.as_ref().is_some_and(|name| name.contains("Windows")) && device.processor.is_some() && device.threads > 0, "{device:?}");
        let letters: Vec<PathBuf> = crate::usage::drives().into_iter().map(|drive| drive.path).collect();
        let disks = disks(&letters);
        println!("{device:?} {disks:?}");
        assert!(disks.len() == letters.len() && disk_number(&letters[0]).is_some());
    }
}
