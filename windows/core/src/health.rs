use crate::usage::SystemUsage;
use serde::Serialize;

#[derive(Clone, Copy, Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub enum Level { Troubled, Untidy, Healthy }

#[derive(Clone, Copy, Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub enum Problem { Disk, Swap, Memory }

/// One number, 0 to 100, for how much room the PC has left to work with.
#[derive(Clone, Debug, PartialEq, Serialize)]
pub struct HealthScore {
    pub value: i32,
    pub level: Level,
    /// Biggest cost first; only those that cost 5 points or more.
    pub problems: Vec<Problem>,
}

pub fn score(usage: &SystemUsage) -> HealthScore {
    let share = |part: i64, whole: i64| if whole > 0 { part as f64 / whole as f64 } else { 0.0 };
    let ramp = |x: f64, from: f64, to: f64| ((x - from) / (to - from)).clamp(0.0, 1.0);

    // Free disk: no cost from 20% up, 25 points at 5%, 60 when full.
    let free = share(usage.disk_free, usage.disk_total);
    let disk = 25.0 * ramp(free, 0.20, 0.05) + 35.0 * ramp(free, 0.05, 0.0);
    // Page file: up to 15 points once as much is in use as there is memory.
    let swap = 15.0 * ramp(share(usage.swap_used, usage.memory_total), 0.10, 1.0);
    // Memory: only the last 15% costs, up to 20.
    let memory = 20.0 * ramp(share(usage.memory_used, usage.memory_total), 0.85, 1.0);

    let value = (100.0 - disk - swap - memory).round() as i32;
    let mut costs = vec![(Problem::Disk, disk), (Problem::Swap, swap), (Problem::Memory, memory)];
    costs.retain(|cost| cost.1 >= 5.0);
    costs.sort_by(|a, b| b.1.total_cmp(&a.1));
    let level = match value { 80.. => Level::Healthy, 50.. => Level::Untidy, _ => Level::Troubled };
    HealthScore { value, level, problems: costs.into_iter().map(|cost| cost.0).collect() }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn usage(memory: i64, swap: i64, free: i64) -> SystemUsage {
        SystemUsage { memory_used: memory, memory_total: 100, swap_used: swap, swap_total: 100, disk_free: free, disk_total: 100 }
    }

    #[test]
    fn scores_like_the_mac_app() {
        assert_eq!(score(&usage(50, 0, 50)), HealthScore { value: 100, level: Level::Healthy, problems: vec![] });
        assert_eq!(score(&usage(50, 0, 5)).value, 75);
        assert_eq!(score(&usage(100, 100, 0)), HealthScore { value: 5, level: Level::Troubled, problems: vec![Problem::Disk, Problem::Memory, Problem::Swap] });
    }
}
