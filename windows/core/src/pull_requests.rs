//! What GitHub says about pull requests, through the user's own `gh` tool. The only network in the core.

use crate::shell;
use crate::work::{self, WorkItem, WorkState};
use serde::{Deserialize, Serialize};
use std::collections::HashMap;
use std::path::{Path, PathBuf};

#[derive(Clone, Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct PullRequest {
    pub number: u64,
    pub url: String,
    pub state: PullState,
    pub is_approved: bool,
    pub changes_requested: bool,
    pub has_failed_checks: bool,
    /// The last commit GitHub has for this pull request.
    pub head: String,
    /// The branch it goes into.
    pub base: String,
    /// Merged, and into the project's main branch rather than another task's.
    pub is_in_main: bool,
}

#[derive(Clone, Copy, Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub enum PullState { Open, Draft, Merged, Closed }

/// A pull request the user made, in any project on GitHub.
#[derive(Clone, Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct OwnPullRequest {
    pub number: u64,
    pub title: String,
    pub project: String,
    pub url: String,
    /// Seconds since 1970.
    pub date: i64,
    pub stage: Stage,
    pub trouble: Option<Trouble>,
}

#[derive(Clone, Copy, Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub enum Stage { NeedsYou, Ready, Waiting, Draft, Merged }

#[derive(Clone, Copy, Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub enum Trouble { Conflict, FailedChecks, ChangesRequested, ChecksRunning }

#[derive(Clone, Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase", tag = "kind")]
pub enum Problem {
    NotInstalled,
    NotSignedIn,
    /// Projects none of the signed-in accounts could read, or GitHub was out of reach.
    Unreadable { names: Vec<String> },
}

/// A full path only, never the current folder. Apps do not get the PATH of the user's shell.
fn executable() -> Option<PathBuf> {
    let name = if cfg!(windows) { "gh.exe" } else { "gh" };
    #[cfg(windows)]
    {
        let known = std::env::var_os("ProgramFiles").map(|folder| Path::new(&folder).join("GitHub CLI").join(name));
        if let Some(path) = known.filter(|path| path.is_file()) { return Some(path) }
        let known = std::env::var_os("LOCALAPPDATA").map(|folder| Path::new(&folder).join("Microsoft").join("WinGet").join("Links").join(name));
        if let Some(path) = known.filter(|path| path.is_file()) { return Some(path) }
    }
    let separator = if cfg!(windows) { ';' } else { ':' };
    std::env::var_os("PATH")?.to_string_lossy().split(separator)
        .filter(|folder| Path::new(folder).is_absolute())
        .map(|folder| Path::new(folder).join(name))
        .find(|path| path.is_file())
}

/// Whether GitHub's own tool is where Prune looks for it.
pub fn is_installed() -> bool { executable().is_some() }

/// Whether a project talks to GitHub at all.
pub fn is_on_github(repo: &Path) -> bool { shell::git(&["remote", "-v"], repo).is_some_and(|text| text.contains("github")) }

const WAIT: std::time::Duration = std::time::Duration::from_secs(20);

/// Runs gh and waits at most `WAIT`, then kills that child only. Stdout is read on a thread of its own,
/// so a long answer cannot block. None when gh failed, was stopped, or could not start.
fn run(gh: &Path, arguments: &[&str], folder: Option<&Path>, environment: &[(&str, String)]) -> Option<String> {
    let mut command = shell::command(&gh.to_string_lossy());
    command.args(arguments).stdout(std::process::Stdio::piped()).stderr(std::process::Stdio::null());
    if let Some(folder) = folder { command.current_dir(folder); }
    for (name, value) in environment { command.env(name, value); }
    let mut child = command.spawn().ok()?;
    let mut pipe = child.stdout.take()?;
    let reader = std::thread::spawn(move || {
        use std::io::Read;
        let mut text = String::new();
        pipe.read_to_string(&mut text).ok().map(|_| text)
    });
    let start = std::time::Instant::now();
    let status = loop {
        match child.try_wait() {
            Ok(Some(status)) => break Some(status),
            Ok(None) => {}
            Err(_) => break None,
        }
        if start.elapsed() >= WAIT { break None }
        std::thread::sleep(std::time::Duration::from_millis(50));
    };
    if status.is_none() {
        let _ = child.kill();
        let _ = child.wait();
    }
    // Only a finished gh is read to the end: something it started may still hold the pipe of a stopped one.
    if status?.success() { reader.join().ok().flatten() } else { None }
}

/// GitHub's tool must never ask a question, print colours or call home.
fn environment() -> Vec<(&'static str, String)> {
    [("GH_PROMPT_DISABLED", "1"), ("GH_NO_UPDATE_NOTIFIER", "1"), ("DO_NOT_TRACK", "1"), ("NO_COLOR", "1")]
        .into_iter().map(|(name, value)| (name, value.to_string())).collect()
}

#[derive(Clone, Debug, Deserialize)]
struct Account {
    login: String,
    host: String,
    active: bool,
    state: String,
}

#[derive(Deserialize)]
struct Status { hosts: HashMap<String, Vec<Account>> }

/// The signed-in accounts that work, the active one first. None when there are none.
fn accounts(gh: &Path) -> Option<Vec<Account>> {
    let json = run(gh, &["auth", "status", "--json", "hosts"], None, &environment())?;
    let status: Status = serde_json::from_str(&json).ok()?;
    let mut working: Vec<Account> = status.hosts.into_values().flatten().filter(|account| account.state == "success").collect();
    working.sort_by_key(|account| !account.active);
    (!working.is_empty()).then_some(working)
}

/// gh keeps the token. An account that is not the active one gets its token handed straight back to gh
/// for that one command only: never stored, never in an argument, never in an error text.
fn run_as(gh: &Path, arguments: &[&str], folder: Option<&Path>, account: &Account) -> Option<String> {
    let mut environment = environment();
    if !account.active {
        let token = run(gh, &["auth", "token", "--hostname", &account.host, "--user", &account.login], None, &environment)?;
        let name = if account.host == "github.com" { "GH_TOKEN" } else { "GH_ENTERPRISE_TOKEN" };
        environment.push((name, token.trim().to_string()));
    }
    run(gh, arguments, folder, &environment)
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct Answer {
    number: u64,
    url: String,
    state: String,
    is_draft: bool,
    review_decision: Option<String>,
    status_check_rollup: Option<Vec<Check>>,
    head_ref_oid: String,
    base_ref_name: String,
    is_cross_repository: bool,
}

#[derive(Deserialize)]
struct Check {
    conclusion: Option<String>,
    state: Option<String>,
}

/// The pull request for exactly this commit, or else the newest one, open ones first.
fn pick(from: &str, head: &str, bases: &[String]) -> Option<PullRequest> {
    let answers: Vec<Answer> = serde_json::from_str(from).ok()?;
    // Someone else's fork may use the same branch name.
    let mut own: Vec<Answer> = answers.into_iter()
        .filter(|answer| !answer.is_cross_repository || answer.head_ref_oid == head)
        .filter(|answer| answer.url.starts_with("https://"))
        .collect();
    own.sort_by_key(|answer| std::cmp::Reverse(answer.number));
    let answer = own.iter().find(|answer| answer.state == "OPEN")
        .or_else(|| own.iter().find(|answer| answer.head_ref_oid == head))
        .or_else(|| own.first())?;
    let state = match answer.state.as_str() {
        "MERGED" => PullState::Merged,
        "CLOSED" => PullState::Closed,
        _ => if answer.is_draft { PullState::Draft } else { PullState::Open },
    };
    let failed = answer.status_check_rollup.as_ref().is_some_and(|checks| checks.iter().any(|check| {
        const FAILURES: &[&str] = &["FAILURE", "ERROR", "TIMED_OUT", "STARTUP_FAILURE"];
        FAILURES.contains(&check.conclusion.as_deref().or(check.state.as_deref()).unwrap_or(""))
    }));
    Some(PullRequest {
        number: answer.number,
        url: answer.url.clone(),
        state,
        is_approved: answer.review_decision.as_deref() == Some("APPROVED"),
        changes_requested: answer.review_decision.as_deref() == Some("CHANGES_REQUESTED"),
        has_failed_checks: failed,
        head: answer.head_ref_oid.clone(),
        base: answer.base_ref_name.clone(),
        is_in_main: state == PullState::Merged && bases.contains(&answer.base_ref_name),
    })
}

const FIELDS: &str = "number,url,state,isDraft,reviewDecision,statusCheckRollup,headRefOid,baseRefName,isCrossRepository";

/// Nil when no account can read the project.
fn read(tasks: &[&WorkItem], repo: &Path, gh: &Path, accounts: &[Account]) -> Option<HashMap<PathBuf, PullRequest>> {
    let bases: Vec<String> = work::base_refs(repo).into_iter()
        .map(|base| base.strip_prefix("origin/").map_or_else(|| base.clone(), String::from))
        .collect();
    // People with a work and a private account: the one that can read the project is used for all its tasks.
    for account in accounts {
        let mut found = HashMap::new();
        let mut readable = true;
        for task in tasks {
            let Some(branch) = &task.worktree.branch else { continue };
            let arguments = ["pr", "list", "--head", branch, "--state", "all", "--limit", "10", "--json", FIELDS];
            let Some(json) = run_as(gh, &arguments, Some(repo), account) else { readable = false; break };
            if let Some(pull) = pick(&json, &task.worktree.head, &bases) {
                found.insert(task.worktree.path.clone(), pull);
            }
        }
        if readable { return Some(found) }
    }
    None
}

/// The pull request of every task's branch, by worktree path.
pub fn of_tasks(items: &[WorkItem]) -> (HashMap<PathBuf, PullRequest>, Option<Problem>) {
    let Some(gh) = executable() else { return (HashMap::new(), Some(Problem::NotInstalled)) };
    let Some(accounts) = accounts(&gh) else { return (HashMap::new(), Some(Problem::NotSignedIn)) };
    let tasks: Vec<&WorkItem> = items.iter()
        .filter(|item| !item.worktree.is_main && item.worktree.branch.is_some() && item.state != WorkState::Missing)
        .collect();
    let mut groups: Vec<(&Path, Vec<&WorkItem>)> = Vec::new();
    for task in tasks {
        match groups.iter_mut().find(|(repo, _)| *repo == task.repo.as_path()) {
            Some((_, list)) => list.push(task),
            None => groups.push((task.repo.as_path(), vec![task])),
        }
    }
    let found = std::sync::Mutex::new(HashMap::new());
    let unreadable = std::sync::Mutex::new(Vec::new());
    let next = std::sync::atomic::AtomicUsize::new(0);
    // GitHub answers one project at a time; four at once is enough to wait on.
    std::thread::scope(|threads| {
        for _ in 0..groups.len().min(4) {
            threads.spawn(|| {
                while let Some((repo, tasks)) = groups.get(next.fetch_add(1, std::sync::atomic::Ordering::Relaxed)) {
                    if !is_on_github(repo) { continue }
                    match read(tasks, repo, &gh, &accounts) {
                        Some(pulls) => found.lock().unwrap().extend(pulls),
                        None => {
                            let name = repo.file_name().unwrap_or(repo.as_os_str());
                            unreadable.lock().unwrap().push(name.to_string_lossy().into_owned());
                        }
                    }
                }
            });
        }
    });
    let mut names: Vec<String> = unreadable.into_inner().unwrap();
    names.sort();
    let problem = (!names.is_empty()).then_some(Problem::Unreadable { names });
    (found.into_inner().unwrap(), problem)
}

const OWN_QUERY: &str = "query { viewer { open: pullRequests(states: OPEN, first: 50, orderBy: {field: UPDATED_AT, direction: DESC}) { nodes { ...F commits(last: 1) { nodes { commit { statusCheckRollup { state } } } } } } merged: pullRequests(states: MERGED, first: 100, orderBy: {field: UPDATED_AT, direction: DESC}) { nodes { ...F } } } } fragment F on PullRequest { number title url isDraft reviewDecision mergeable updatedAt mergedAt repository { name } }";

/// The user's own pull requests in every project, newest first. None when no account could answer.
pub fn own(now: i64) -> (Option<Vec<OwnPullRequest>>, Option<Problem>) {
    let Some(gh) = executable() else { return (None, Some(Problem::NotInstalled)) };
    let Some(accounts) = accounts(&gh) else { return (None, Some(Problem::NotSignedIn)) };
    let query = format!("query={OWN_QUERY}");
    let mut failed = Vec::new();
    let mut merged: HashMap<String, OwnPullRequest> = HashMap::new();
    let mut read = false;
    for account in &accounts {
        let arguments = ["api", "graphql", "--hostname", account.host.as_str(), "-f", query.as_str()];
        match run_as(&gh, &arguments, None, account).and_then(|json| own_from(&json, now)) {
            Some(found) => {
                read = true;
                // The same pull request may come back from two accounts.
                for request in found { merged.insert(request.url.clone(), request); }
            }
            // An account that could not answer is named, so half a list is never read as "nothing at all".
            None => failed.push(account.login.clone()),
        }
    }
    failed.sort();
    let mut list: Vec<OwnPullRequest> = merged.into_values().collect();
    list.sort_by(newest_first);
    (read.then_some(list), (!failed.is_empty()).then_some(Problem::Unreadable { names: failed }))
}

fn newest_first(one: &OwnPullRequest, other: &OwnPullRequest) -> std::cmp::Ordering {
    other.date.cmp(&one.date).then_with(|| other.url.cmp(&one.url))
}

#[derive(Deserialize)]
struct OwnAnswer { data: OwnData }

#[derive(Deserialize)]
struct OwnData { viewer: Viewer }

#[derive(Deserialize)]
struct Viewer { open: Nodes, merged: Nodes }

// A project behind a company sign-in comes back as null: the rest of the list still counts.
#[derive(Deserialize)]
struct Nodes { nodes: Vec<Option<Request>> }

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct Request {
    number: u64,
    title: String,
    url: String,
    is_draft: bool,
    review_decision: Option<String>,
    mergeable: Option<String>,
    updated_at: String,
    merged_at: Option<String>,
    repository: Repository,
    /// Asked for open ones only, because reading checks is slow.
    commits: Option<Commits>,
}

#[derive(Deserialize)]
struct Repository { name: String }

#[derive(Deserialize)]
struct Commits { nodes: Vec<CommitNode> }

#[derive(Deserialize)]
struct CommitNode { commit: Commit }

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct Commit { status_check_rollup: Option<Rollup> }

#[derive(Deserialize)]
struct Rollup { state: Option<String> }

/// The pull requests in GitHub's answer, newest first. None when it is not that answer.
fn own_from(json: &str, now: i64) -> Option<Vec<OwnPullRequest>> {
    let answer: OwnAnswer = serde_json::from_str(json).ok()?;
    let oldest = now - 7 * 24 * 60 * 60;
    let mut found = Vec::new();
    for request in answer.data.viewer.open.nodes.into_iter().flatten() {
        let Some(date) = stamp(&request.updated_at) else { continue };
        if !request.url.starts_with("https://") { continue }
        let (stage, trouble) = stage_of(&request);
        found.push(OwnPullRequest {
            number: request.number, title: request.title, project: request.repository.name,
            url: request.url, date, stage, trouble,
        });
    }
    for request in answer.data.viewer.merged.nodes.into_iter().flatten() {
        let Some(date) = request.merged_at.as_deref().and_then(stamp) else { continue };
        if date < oldest || !request.url.starts_with("https://") { continue }
        found.push(OwnPullRequest {
            number: request.number, title: request.title, project: request.repository.name,
            url: request.url, date, stage: Stage::Merged, trouble: None,
        });
    }
    found.sort_by(newest_first);
    Some(found)
}

/// Stage for an open one, first match wins.
fn stage_of(request: &Request) -> (Stage, Option<Trouble>) {
    let checks = request.commits.as_ref()
        .and_then(|commits| commits.nodes.last())
        .and_then(|node| node.commit.status_check_rollup.as_ref())
        .and_then(|rollup| rollup.state.as_deref());
    if request.is_draft { return (Stage::Draft, None) }
    if request.mergeable.as_deref() == Some("CONFLICTING") { return (Stage::NeedsYou, Some(Trouble::Conflict)) }
    if matches!(checks, Some("FAILURE" | "ERROR")) { return (Stage::NeedsYou, Some(Trouble::FailedChecks)) }
    if request.review_decision.as_deref() == Some("CHANGES_REQUESTED") { return (Stage::NeedsYou, Some(Trouble::ChangesRequested)) }
    if request.review_decision.as_deref() == Some("APPROVED") {
        if matches!(checks, None | Some("SUCCESS")) { return (Stage::Ready, None) }
        return (Stage::Waiting, Some(Trouble::ChecksRunning));
    }
    (Stage::Waiting, None)
}

/// Seconds since 1970 for "2026-12-15T10:00:00Z" and one with fractional seconds, or None.
fn stamp(text: &str) -> Option<i64> {
    let text = text.strip_suffix('Z')?;
    let (day, time) = text.split_once('T')?;
    let time = match time.split_once('.') {
        Some((whole, fraction)) if !fraction.is_empty() && fraction.bytes().all(|byte| byte.is_ascii_digit()) => whole,
        Some(_) => return None,
        None => time,
    };
    let mut parts = day.split('-').map(|part| part.parse::<i64>().ok());
    let (year, month, day) = (parts.next()??, parts.next()??, parts.next()??);
    let mut parts = time.split(':').map(|part| part.parse::<i64>().ok());
    let (hour, minute, second) = (parts.next()??, parts.next()??, parts.next()??);
    if !(1..=12).contains(&month) || !(1..=31).contains(&day) || hour > 23 || minute > 59 || second > 59 { return None }
    // Counts from 1 March, so the leap day comes last.
    let (year, month) = if month > 2 { (year, month - 3) } else { (year - 1, month + 9) };
    let days = year * 365 + year / 4 - year / 100 + year / 400 + (month * 153 + 2) / 5 + day - 1 - 719_468;
    Some(days * 86_400 + hour * 3_600 + minute * 60 + second)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn answer(number: u64, state: &str, head: &str, base: &str, fork: bool, review: &str, checks: &str) -> String {
        format!(r#"{{"number":{number},"url":"https://github.com/a/b/pull/{number}","state":"{state}","isDraft":false,"reviewDecision":"{review}","statusCheckRollup":[{checks}],"headRefOid":"{head}","baseRefName":"{base}","isCrossRepository":{fork}}}"#)
    }

    #[test]
    fn picks_the_pull_request_of_this_task() {
        let read = |json: &[String]| pick(&format!("[{}]", json.join(",")), "aaa", &["main".into()]);
        assert_eq!(read(&[]), None);
        assert_eq!(read(&[answer(1, "MERGED", "aaa", "main", false, "", "")]).map(|pull| pull.is_in_main), Some(true));
        assert_eq!(read(&[answer(1, "MERGED", "aaa", "other-task", false, "", "")]).map(|pull| pull.is_in_main), Some(false));
        assert_eq!(read(&[answer(1, "MERGED", "aaa", "main", false, "", ""), answer(2, "OPEN", "bbb", "main", false, "", "")]).map(|pull| pull.number), Some(2));
        assert_eq!(read(&[answer(3, "OPEN", "bbb", "main", true, "", "")]), None);
        let failing = read(&[answer(4, "OPEN", "aaa", "main", false, "APPROVED", r#"{"conclusion":"SUCCESS"},{"state":"FAILURE"}"#)]).unwrap();
        assert!(failing.is_approved && failing.has_failed_checks);
        assert_eq!(pick("not json", "aaa", &["main".into()]), None);
    }

    const UPDATED: &str = "2026-12-15T10:00:00Z";

    fn owned(open: &[String], merged: &[String]) -> String {
        format!(r#"{{"data":{{"viewer":{{"open":{{"nodes":[{}]}},"merged":{{"nodes":[{}]}}}}}}}}"#, open.join(","), merged.join(","))
    }

    /// None fields are written as JSON null, like GitHub leaves them.
    fn open_node(number: u64, updated: &str, draft: bool, review: Option<&str>,
                 mergeable: Option<&str>, checks: Option<&str>, commits: Option<&str>) -> String {
        let text = |value: Option<&str>| value.map_or_else(|| "null".to_string(), |value| format!("\"{value}\""));
        let nodes = commits.map_or_else(
            || format!(r#"[{{"commit":{{"statusCheckRollup":{{"state":{}}}}}}}]"#, text(checks)),
            String::from,
        );
        format!(r#"{{"number":{number},"title":"Title {number}","url":"https://github.com/a/b/pull/{number}","isDraft":{draft},"reviewDecision":{},"mergeable":{},"updatedAt":"{updated}","mergedAt":null,"repository":{{"name":"b"}},"commits":{{"nodes":{nodes}}}}}"#, text(review), text(mergeable))
    }

    fn merged_node(number: u64, merged: &str) -> String {
        let json = open_node(number, UPDATED, false, None, None, None, None);
        json.replace(r#""mergedAt":null"#, &format!(r#""mergedAt":"{merged}""#))
    }

    fn now() -> i64 { stamp("2026-12-15T12:00:00Z").unwrap() }

    #[test]
    fn stages_the_users_own_pull_requests() {
        let json = owned(&[
            open_node(1, UPDATED, true, None, Some("CONFLICTING"), Some("FAILURE"), None),
            open_node(2, UPDATED, false, None, Some("CONFLICTING"), Some("FAILURE"), None),
            open_node(3, UPDATED, false, None, None, Some("FAILURE"), None),
            open_node(4, UPDATED, false, None, None, Some("ERROR"), None),
            open_node(5, UPDATED, false, Some("CHANGES_REQUESTED"), None, Some("SUCCESS"), None),
            open_node(6, UPDATED, false, Some("APPROVED"), None, None, Some("[]")),
            open_node(7, UPDATED, false, Some("APPROVED"), None, Some("SUCCESS"), None),
            open_node(8, UPDATED, false, None, None, Some("SUCCESS"), None),
            open_node(9, UPDATED, false, Some("APPROVED"), None, Some("PENDING"), None),
        ], &[]);
        let found = own_from(&json, now()).unwrap();
        let numbers: Vec<u64> = found.iter().map(|pull| pull.number).collect();
        assert_eq!(numbers, [9, 8, 7, 6, 5, 4, 3, 2, 1]);
        let stages: Vec<Stage> = found.iter().map(|pull| pull.stage).collect();
        assert_eq!(stages, [Stage::Waiting, Stage::Waiting, Stage::Ready, Stage::Ready, Stage::NeedsYou, Stage::NeedsYou, Stage::NeedsYou, Stage::NeedsYou, Stage::Draft]);
        let troubles: Vec<Option<Trouble>> = found.iter().map(|pull| pull.trouble).collect();
        assert_eq!(troubles, [Some(Trouble::ChecksRunning), None, None, None, Some(Trouble::ChangesRequested), Some(Trouble::FailedChecks), Some(Trouble::FailedChecks), Some(Trouble::Conflict), None]);
        assert_eq!(found.first().map(|pull| pull.title.as_str()), Some("Title 9"));
        assert_eq!(found.first().map(|pull| pull.project.as_str()), Some("b"));
    }

    #[test]
    fn skips_pull_requests_github_would_not_show() {
        let json = owned(
            &[open_node(1, UPDATED, false, None, None, None, None), "null".into(),
              open_node(2, UPDATED, false, None, None, None, None)],
            &["null".into(), merged_node(3, "2026-12-10T09:00:00Z")],
        );
        let found = own_from(&json, now()).unwrap();
        let numbers: Vec<u64> = found.iter().map(|pull| pull.number).collect();
        assert_eq!(numbers, [2, 1, 3]);
    }

    #[test]
    fn reads_the_missing_parts_of_an_own_pull_request() {
        let json = owned(
            &[open_node(1, "2026-12-01T10:00:00Z", false, None, None, None, Some("[]"))],
            &[merged_node(2, "2026-12-10T09:00:00Z")],
        );
        let found = own_from(&json, now()).unwrap();
        let numbers: Vec<u64> = found.iter().map(|pull| pull.number).collect();
        assert_eq!(numbers, [2, 1]);
        let stages: Vec<Stage> = found.iter().map(|pull| pull.stage).collect();
        assert_eq!(stages, [Stage::Merged, Stage::Waiting]);
        assert_eq!(found.first().map(|pull| pull.date), stamp("2026-12-10T09:00:00Z"));
    }

    #[test]
    fn keeps_only_pull_requests_merged_in_the_last_seven_days() {
        let json = owned(&[], &[
            merged_node(1, "2026-12-09T12:00:00Z"),
            merged_node(2, "2026-12-08T11:59:59Z"),
        ]);
        let found = own_from(&json, now()).unwrap();
        let numbers: Vec<u64> = found.iter().map(|pull| pull.number).collect();
        assert_eq!(numbers, [1]);
    }

    #[test]
    fn reads_nothing_from_an_answer_github_would_not_give() {
        assert_eq!(own_from("not json", now()), None);
        assert_eq!(own_from("{}", now()), None);
    }

    #[test]
    fn reads_dates_in_utc_only() {
        assert_eq!(stamp("2026-12-15T10:00:00Z"), Some(1_797_328_800));
        assert_eq!(stamp("2026-12-15T10:00:00.123Z"), Some(1_797_328_800));
        assert_eq!(stamp("2026-12-15T10:00:00+01:00"), None);
        assert_eq!(stamp("2026-12-15 10:00:00Z"), None);
        assert_eq!(stamp("2026-13-15T10:00:00Z"), None);
        assert_eq!(stamp("2026-12-15T10:00:00.Z"), None);
        assert_eq!(stamp("yesterday"), None);
    }

    #[test]
    fn keeps_only_answers_whose_url_is_https() {
        let json = owned(&[open_node(1, UPDATED, false, None, None, None, None)], &[]);
        assert_eq!(own_from(&json, now()).unwrap().len(), 1);
        let unsafe_own = json.replace("https://github.com/a/b/pull/1", "http://github.com/a/b/pull/1");
        assert_eq!(own_from(&unsafe_own, now()).unwrap(), vec![]);
        let pull = answer(5, "OPEN", "aaa", "main", false, "", "").replace("https://github.com", "http://github.com");
        assert_eq!(pick(&format!("[{pull}]"), "aaa", &["main".into()]), None);
    }
}
