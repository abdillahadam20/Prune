//! The same work for many things, a few at a time.

use std::sync::atomic::{AtomicUsize, Ordering};
use std::sync::Mutex;

/// For git and for measuring. Both wait for the disk most of the time, but too many at once would slow the PC down.
pub const GIT: usize = 6;
pub const SIZES: usize = 4;

/// The answers come in the order of the jobs. An answer that never came, because its job broke, is left out.
pub fn each<'a, Job: Sync, Answer: Send>(jobs: &'a [Job], at_once: usize, work: impl Fn(&'a Job) -> Answer + Sync) -> Vec<Answer> {
    let next = AtomicUsize::new(0);
    let found = Mutex::new(Vec::with_capacity(jobs.len()));
    std::thread::scope(|threads| {
        for _ in 0..jobs.len().min(at_once) {
            threads.spawn(|| {
                loop {
                    let index = next.fetch_add(1, Ordering::Relaxed);
                    let Some(job) = jobs.get(index) else { break };
                    let answer = work(job);
                    if let Ok(mut found) = found.lock() { found.push((index, answer)) }
                }
            });
        }
    });
    let mut found = found.into_inner().unwrap_or_default();
    found.sort_by_key(|(index, _)| *index);
    found.into_iter().map(|(_, answer)| answer).collect()
}

#[cfg(test)]
mod tests {
    #[test]
    fn answers_in_order_whatever_finishes_first() {
        let jobs: Vec<u64> = (0..20).collect();
        let answers = super::each(&jobs, 4, |job| { std::thread::sleep(std::time::Duration::from_millis(5 * (job % 3))); job * 2 });
        assert_eq!(answers, jobs.iter().map(|job| job * 2).collect::<Vec<_>>());
        assert!(super::each(&[] as &[u64], 4, |job| *job).is_empty());
    }
}
