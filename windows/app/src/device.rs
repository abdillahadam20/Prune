//! What this PC is, for the summary on Home. Only reads.

use crate::git::background;
use prune_core::device::{self, Device, DiskState};
use prune_core::usage;

#[tauri::command]
pub async fn read_device() -> Result<Device, String> { background(device::read).await }

/// Kept apart, because Windows takes a second or two for it.
#[tauri::command]
pub async fn read_disk_states() -> Result<Vec<DiskState>, String> {
    background(|| device::disks(&usage::drives().into_iter().map(|drive| drive.path).collect::<Vec<_>>())).await
}
