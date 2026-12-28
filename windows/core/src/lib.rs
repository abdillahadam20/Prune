//! What Prune for Windows and Linux knows and does, without any screen.
//! Names and rules follow `Sources/PruneCore`, so a fix in one is easy to find in the other.

// The modules only for Linux are built on a Mac too, so their tests run there. Those with a half only for Windows keep it on Linux, for the same reason.
pub mod app_updater;
#[cfg_attr(target_os = "linux", allow(dead_code, unused_imports))]
pub mod apps;
pub mod branches;
pub mod caches;
pub mod cleaner;
#[cfg(unix)]
#[cfg_attr(not(target_os = "linux"), allow(dead_code))]
mod desktop;
#[cfg_attr(target_os = "linux", allow(dead_code, unused_imports))]
pub mod device;
pub mod disk_map;
pub mod docker;
pub mod feedback;
pub mod folder_contents;
pub mod folder_picker;
pub mod folder_size;
pub mod folders;
pub mod git_writer;
pub mod health;
pub mod history;
pub mod icons;
#[cfg_attr(target_os = "linux", allow(dead_code, unused_imports))]
pub mod installed;
#[cfg(unix)]
#[cfg_attr(not(target_os = "linux"), allow(dead_code))]
mod linux;
pub mod local_files;
pub mod open_in;
pub mod parallel;
#[cfg(unix)]
#[cfg_attr(not(target_os = "linux"), allow(dead_code))]
mod packages;
pub mod paths;
pub mod processes;
pub mod pull_requests;
#[cfg_attr(target_os = "linux", allow(dead_code, unused_imports))]
pub mod registry;
pub mod repo_finder;
pub mod servers;
pub mod shell;
pub mod sign_in;
#[cfg_attr(target_os = "linux", allow(dead_code, unused_imports))]
pub mod startup;
pub mod thumbnails;
#[cfg(unix)]
#[cfg_attr(not(target_os = "linux"), allow(dead_code))]
mod trash;
pub mod uninstaller;
pub mod usage;
pub mod web_page;
pub mod work;
pub mod work_details;
pub mod working_copy;
