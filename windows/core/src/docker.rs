//! Docker, reached only through its own command. Scanning reads; `clean` deletes for good, so call that only from
//! the plan, after the user confirmed. Volumes and containers are left out on purpose: they hold the user's data.

use crate::cleaner::{Note, Outcome, Reason};
use crate::shell;
use serde::Deserialize;
use std::collections::HashSet;
use std::path::PathBuf;
use std::time::Duration;

/// The only parts of Docker that Prune may ever clean.
#[derive(Clone, Copy, Debug, PartialEq)]
pub enum Part { BuildCache, Images }

pub static ALL: &[Part] = &[Part::BuildCache, Part::Images];

impl Part {
    pub fn id(self) -> &'static str { match self { Part::BuildCache => "docker:buildCache", Part::Images => "docker:images" } }
    /// Docker cannot tell whether someone still wants an old image, so only the user ticks those.
    pub fn starts_ticked(self) -> bool { self == Part::BuildCache }
}

pub fn find(id: &str) -> Option<Part> { ALL.iter().copied().find(|part| part.id() == id) }

const READING: Duration = Duration::from_secs(30);
const DELETING: Duration = Duration::from_secs(600);

/// What the command printed, or None when it failed or took longer.
type Run<'a> = &'a dyn Fn(&[&str], Duration) -> Option<String>;

/// Runs `work` with the Docker on this PC. None when there is none, or when its settings point to another computer.
fn on_this_pc<T>(work: impl FnOnce(Run) -> T) -> Option<T> {
    let program = executable()?;
    let answer = shell::run_within(&program, &["context", "inspect", "--format", "{{.Endpoints.docker.Host}}"], None, &[], Duration::from_secs(10))?;
    let host = answer.trim().to_string();
    if !is_local(&host) { return None }
    // Named outright, so nothing can switch to another server in between. A builder can be elsewhere too.
    let environment = [("DOCKER_HOST", host), ("BUILDX_BUILDER", "default".to_string()), ("DOCKER_CLI_HINTS", "false".to_string())];
    Some(work(&|arguments, wait| shell::run_within(&program, arguments, None, &environment, wait)))
}

/// A full path only, never the current folder.
fn executable() -> Option<PathBuf> {
    let name = if cfg!(windows) { "docker.exe" } else { "docker" };
    let known = std::env::var_os("ProgramFiles").map(|folder| ["Docker", "Docker", "resources", "bin", name].iter().fold(PathBuf::from(folder), |path, part| path.join(part)));
    if let Some(path) = known.filter(|path| path.is_file()) { return Some(path) }
    std::env::split_paths(&std::env::var_os("PATH")?).filter(|folder| folder.is_absolute()).map(|folder| folder.join(name)).find(|path| path.is_file())
}

/// A pipe can also be on another PC: `npipe:////server/pipe/...`.
fn is_local(host: &str) -> bool { (host.starts_with("npipe:////./pipe/") || host.starts_with("unix:///")) && !host.contains('\n') }

/// What can go, with what Docker says would come free. Empty when Docker is not running; it is never started for this.
pub fn scan() -> Vec<(Part, i64)> { on_this_pc(scan_with).unwrap_or_default() }

fn scan_with(run: Run) -> Vec<(Part, i64)> {
    let Some(usage) = usage(run) else { return vec![] };
    ALL.iter().map(|part| (*part, usage.size(*part))).filter(|(_, bytes)| *bytes > 0).collect()
}

#[derive(Debug, PartialEq)]
struct Usage {
    build_cache: i64,
    /// Id, and size without what it shares with other images.
    images: Vec<(String, i64)>,
}

impl Usage {
    fn size(&self, part: Part) -> i64 {
        match part { Part::BuildCache => self.build_cache, Part::Images => self.images.iter().map(|(_, bytes)| bytes).sum() }
    }
}

#[derive(Deserialize)]
struct Answer { images: Option<Vec<Image>>, builds: Option<Vec<Build>> }

#[derive(Deserialize)]
#[serde(rename_all = "PascalCase")]
struct Image {
    #[serde(rename = "ID")]
    id: String,
    repository: String,
    tag: String,
    containers: String,
    unique_size: String,
}

#[derive(Deserialize)]
#[serde(rename_all = "PascalCase")]
struct Build { size: String, in_use: String, shared: String }

fn usage(run: Run) -> Option<Usage> {
    let format = r#"{"images":{{json .Images}},"builds":{{json .BuildCache}}}"#;
    let mut usage = read(&run(&["system", "df", "--verbose", "--format", format], READING)?)?;
    if usage.images.is_empty() { return Some(usage) }
    // An image fetched by its digest has no name in that list either, but someone asked for it.
    let mut question = vec!["image", "inspect", "--format", "{{.Id}} {{json .RepoTags}} {{json .RepoDigests}}"];
    question.extend(usage.images.iter().map(|(id, _)| id.as_str()));
    let names = run(&question, READING).unwrap_or_default();
    let nameless: HashSet<&str> = names.lines().filter_map(nameless_id).collect();
    usage.images.retain(|(id, _)| nameless.contains(id.as_str()));
    Some(usage)
}

fn read(text: &str) -> Option<Usage> {
    let answer: Answer = serde_json::from_str(text).ok()?;
    let images = answer.images.unwrap_or_default().into_iter()
        // Unknown is "N/A", and then it may be in use.
        .filter(|image| image.repository == "<none>" && image.tag == "<none>" && image.containers == "0" && is_id(&image.id))
        .filter_map(|image| { let size = bytes(&image.unique_size)?; Some((image.id, size)) }).collect();
    let build_cache = answer.builds.unwrap_or_default().iter().filter(|build| build.in_use == "false" && build.shared == "false")
        .filter_map(|build| bytes(&build.size)).sum();
    Some(Usage { build_cache, images })
}

fn nameless_id(line: &str) -> Option<&str> {
    let (id, names) = line.trim().split_once(' ')?;
    let is_nameless = names.split('"').filter(|name| name.contains('@') || name.contains(':')).all(|name| name.starts_with("<none>"));
    (is_id(id) && is_nameless).then_some(id)
}

fn is_id(text: &str) -> bool {
    text.strip_prefix("sha256:").is_some_and(|hash| hash.len() == 64 && hash.bytes().all(|byte| matches!(byte, b'0'..=b'9' | b'a'..=b'f')))
}

/// Docker writes "1.23GB" and counts in thousands.
fn bytes(text: &str) -> Option<i64> {
    let (unit, factor) = [("kB", 1e3), ("MB", 1e6), ("GB", 1e9), ("TB", 1e12), ("B", 1.0)].into_iter().find(|(unit, _)| text.ends_with(unit))?;
    let number: f64 = text.strip_suffix(unit)?.parse().ok()?;
    (0.0..1e6).contains(&number).then_some((number * factor) as i64)
}

pub fn clean(part: Part) -> Outcome { on_this_pc(|run| clean_with(part, run)).unwrap_or(Outcome::Skipped { reason: Reason::DockerClosed }) }

fn clean_with(part: Part, run: Run) -> Outcome {
    let Some(before) = usage(run) else { return Outcome::Skipped { reason: Reason::DockerClosed } };
    if before.size(part) == 0 { return Outcome::Skipped { reason: Reason::InUseOrEmpty } }
    match part {
        // Docker itself keeps what a running build uses.
        Part::BuildCache => { run(&["builder", "prune", "--all", "--force"], DELETING); }
        // Not `image prune`, which also takes images fetched by digest. Never --force: Docker refuses what a container uses.
        Part::Images => for some in before.images.chunks(100) {
            let mut order = vec!["image", "rm"];
            order.extend(some.iter().map(|(id, _)| id.as_str()));
            run(&order, DELETING);
        },
    }
    // Measured, because Docker may keep a part of it.
    let freed = usage(run).map_or(0, |after| before.size(part) - after.size(part));
    if freed > 0 { Outcome::Done { freed, note: Some(Note::InsideDocker) } } else { Outcome::Failed { reason: Reason::DockerRefused } }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::cell::RefCell;

    fn id(digit: char) -> String { format!("sha256:{}", digit.to_string().repeat(64)) }

    /// Answers like Docker does, and notes what it was asked.
    struct Fake { asked: RefCell<Vec<Vec<String>>>, images: RefCell<Vec<(char, &'static str)>>, builds: RefCell<Vec<(&'static str, bool, bool)>>, is_running: bool, refuses: bool }

    impl Fake {
        fn new() -> Fake {
            Fake {
                asked: RefCell::default(), is_running: true, refuses: false,
                images: RefCell::new(vec![('a', "<none>"), ('b', "<none>"), ('c', "<none>"), ('d', "shop")]),
                builds: RefCell::new(vec![("1.5GB", false, false), ("500MB", false, false), ("2GB", true, false), ("3GB", false, true)]),
            }
        }

        fn run(&self, words: &[&str]) -> Option<String> {
            self.asked.borrow_mut().push(words.iter().map(|word| word.to_string()).collect());
            if !self.is_running { return None }
            match (words[0], words[1]) {
                ("system", "df") => {
                    let images: Vec<String> = self.images.borrow().iter().map(|(key, name)| {
                        let tag = if *name == "<none>" { "<none>" } else { "latest" };
                        // b is used by a container that is stopped.
                        let containers = if *key == 'b' { 1 } else { 0 };
                        format!(r#"{{"ID":"{}","Repository":"{name}","Tag":"{tag}","Containers":"{containers}","Size":"900MB","UniqueSize":"800MB"}}"#, id(*key))
                    }).collect();
                    let builds: Vec<String> = self.builds.borrow().iter().map(|(size, used, shared)| format!(r#"{{"ID":"x","Size":"{size}","InUse":"{used}","Shared":"{shared}"}}"#)).collect();
                    Some(format!("{{\"images\":[{}],\"builds\":[{}]}}\n", images.join(","), builds.join(",")))
                }
                // c was fetched by its digest.
                ("image", "inspect") => Some(words[4..].iter().map(|word| if *word == id('c') { format!("{word} [] [\"postgres@{}\"]\n", id('9')) } else { format!("{word} [] []\n") }).collect()),
                ("builder", "prune") => { if !self.refuses { self.builds.borrow_mut().retain(|(_, used, shared)| *used || *shared) } Some(String::new()) }
                ("image", "rm") => { if !self.refuses { self.images.borrow_mut().retain(|(key, _)| !words.contains(&id(*key).as_str())) } Some(String::new()) }
                _ => None,
            }
        }

        fn clean(&self, part: Part) -> Outcome { clean_with(part, &|words, _| self.run(words)) }
        fn left(&self) -> String { self.images.borrow().iter().map(|(key, _)| *key).collect() }
    }

    #[test]
    fn finds_what_docker_can_miss() {
        let docker = Fake::new();
        assert_eq!(scan_with(&|words, _| docker.run(words)), [(Part::BuildCache, 2_000_000_000), (Part::Images, 800_000_000)]);
    }

    #[test]
    fn cleans_only_the_part_that_was_picked() {
        let docker = Fake::new();
        assert_eq!(docker.clean(Part::BuildCache), Outcome::Done { freed: 2_000_000_000, note: Some(Note::InsideDocker) });
        assert!(docker.builds.borrow().len() == 2 && docker.left() == "abcd");
        assert_eq!(docker.clean(Part::Images), Outcome::Done { freed: 800_000_000, note: Some(Note::InsideDocker) });
        assert_eq!(docker.left(), "bcd");
        assert!(!docker.asked.borrow().iter().flatten().any(|word| word.contains("volume") || word.contains("container") || word == "-f"));
    }

    #[test]
    fn says_when_docker_did_nothing() {
        let docker = Fake { refuses: true, ..Fake::new() };
        assert_eq!(docker.clean(Part::Images), Outcome::Failed { reason: Reason::DockerRefused });
        let docker = Fake { is_running: false, ..Fake::new() };
        assert_eq!(docker.clean(Part::BuildCache), Outcome::Skipped { reason: Reason::DockerClosed });
    }

    #[test]
    fn stays_on_this_pc() {
        assert!(is_local("npipe:////./pipe/dockerDesktopLinuxEngine"));
        for host in ["npipe:////server/pipe/docker_engine", "ssh://me@server", "tcp://10.0.0.2:2375", "tcp://localhost:2375", ""] { assert!(!is_local(host), "{host}") }
        assert!(find("docker:volumes").is_none() && find("npm").is_none());
    }

    #[test]
    fn reads_docker_sizes() {
        assert_eq!([bytes("0B"), bytes("12.5kB"), bytes("1.234GB")], [Some(0), Some(12_500), Some(1_234_000_000)]);
        for text in ["N/A", "", "GB", "-1GB", "nanGB"] { assert_eq!(bytes(text), None, "{text}") }
        // Podman answers to the same name with something else.
        assert!(read("[]").is_none() && read("not json").is_none());
    }
}
