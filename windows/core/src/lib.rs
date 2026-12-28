//! What Prune for Windows knows and does, without any screen.
//! Names and rules follow `Sources/PruneCore`, so a fix in one is easy to find in the other.

pub mod app_updater;
pub mod apps;
pub mod branches;
pub mod caches;
pub mod cleaner;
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
pub mod installed;
pub mod open_in;
pub mod paths;
pub mod processes;
pub mod pull_requests;
pub mod registry;
pub mod repo_finder;
pub mod servers;
pub mod shell;
pub mod sign_in;
pub mod startup;
pub mod thumbnails;
pub mod uninstaller;
pub mod usage;
pub mod web_page;
pub mod work;
pub mod work_details;
pub mod working_copy;
