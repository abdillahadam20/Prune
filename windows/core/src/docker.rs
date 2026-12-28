//! Docker, reached only through its own command. `contents` reads; `clean` and `delete` delete for good, so call those
//! only from the plan, after the user confirmed.

use crate::cleaner::{Note, Outcome, Reason};
use crate::shell;
use serde::{Deserialize, Serialize};
use std::collections::HashSet;
use std::path::PathBuf;
use std::time::Duration;

/// The parts of Docker that Clean offers by itself. Containers and volumes are left out on purpose: they can hold the user's data.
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

/// In the order they can go: a container holds on to its image and its volumes.
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub enum Kind { Container, Volume, Image }

/// One container, volume or image that nothing uses. Never ticked for the user: only they know what is in it.
#[derive(Clone, Debug, PartialEq, Serialize)]
pub struct Thing {
    pub kind: Kind,
    /// What Docker is asked to delete.
    pub id: String,
    pub name: String,
    /// None when Docker does not know.
    pub bytes: Option<i64>,
    /// Two names can belong to the same image. It is only gone when both are.
    #[serde(skip)]
    image: Option<String>,
}

/// What Docker holds.
#[derive(Clone, Debug, PartialEq, Serialize)]
pub struct Contents { pub builds: Vec<Entry>, pub images: Vec<Entry>, pub containers: Vec<Entry>, pub volumes: Vec<Entry> }

impl Contents {
    /// What Clean offers by itself, with what Docker says would come free.
    pub fn parts(&self) -> Vec<(Part, i64)> {
        let size = |entries: &[Entry]| entries.iter().filter(|entry| entry.can_go).filter_map(|entry| entry.bytes).sum();
        [(Part::BuildCache, size(&self.builds)), (Part::Images, size(&self.images))].into_iter().filter(|(_, bytes)| *bytes > 0).collect()
    }

    /// What the user may pick.
    pub fn things(&self) -> impl Iterator<Item = &Thing> {
        [&self.containers, &self.volumes, &self.images].into_iter().flatten().filter_map(|entry| entry.thing.as_ref())
    }
}

#[derive(Clone, Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct Entry {
    pub name: String,
    /// Docker's own words, such as "Exited (0) 3 days ago". Empty when there is nothing to add.
    pub detail: String,
    /// None when Docker does not know.
    pub bytes: Option<i64>,
    pub is_in_use: bool,
    /// Belongs to what Clean offers by itself.
    pub can_go: bool,
    /// Set when the user may pick it.
    pub thing: Option<Thing>,
    /// Only for images.
    #[serde(skip)]
    image: Option<String>,
}

/// None when Docker is not running. It is never started for this.
pub fn contents() -> Option<Contents> { on_this_pc(contents_with).flatten() }

fn contents_with(run: Run) -> Option<Contents> {
    let text = list(run)?;
    let answer: Answer = serde_json::from_str(&text).ok()?;
    let nameless: HashSet<String> = usage_in(&text, run).map(|usage| usage.images.into_iter().map(|(id, _)| id).collect()).unwrap_or_default();
    let sorted = |mut entries: Vec<Entry>| { entries.sort_by_key(|entry| std::cmp::Reverse(entry.bytes)); entries };
    Some(Contents {
        builds: sorted(answer.builds.unwrap_or_default().into_iter().map(|build| Entry {
            can_go: build.can_go(), is_in_use: build.in_use != "false", bytes: bytes(&build.size),
            name: if build.description.is_empty() { build.cache_type } else { build.description }, detail: build.last_used_since, thing: None, image: None,
        }).collect()),
        images: sorted(answer.images.unwrap_or_default().into_iter().map(|image| {
            let name = match (image.repository.as_str(), image.tag.as_str()) { ("<none>", _) => String::new(), (name, "<none>") => name.into(), (name, tag) => format!("{name}:{tag}") };
            let (size, is_in_use, can_go) = (bytes(&image.unique_size), image.containers != "0", nameless.contains(&image.id));
            // By name when it has one: another name for the same image then stays.
            let id = if image.tag == "<none>" || name.is_empty() { image.id.clone() } else { name.clone() };
            let can_pick = !is_in_use && !can_go && is_id(&image.id) && is_word(&id, "._-/:");
            let thing = can_pick.then(|| Thing { kind: Kind::Image, id, name: name.clone(), bytes: size, image: Some(image.id.clone()) });
            Entry { name, detail: image.created_since, bytes: size, is_in_use, can_go, thing, image: Some(image.id) }
        }).collect()),
        containers: sorted(answer.containers.unwrap_or_default().into_iter().map(|container| {
            // "1.2kB (virtual 98MB)": the second number is its image.
            let size = container.size.split(' ').next().and_then(bytes);
            // Paused and restarting ones are still in use.
            let is_in_use = !["Exited", "Created", "Dead"].iter().any(|word| container.status.starts_with(word));
            let can_pick = !is_in_use && container.id.len() >= 12 && is_word(&container.id, "");
            let thing = can_pick.then(|| Thing { kind: Kind::Container, id: container.id, name: container.names.clone(), bytes: size, image: None });
            Entry { name: container.names, detail: container.status, bytes: size, is_in_use, can_go: false, thing, image: None }
        }).collect()),
        volumes: sorted(answer.volumes.unwrap_or_default().into_iter().map(|volume| {
            let (size, is_in_use) = (bytes(&volume.size), volume.links != "0");
            let thing = (!is_in_use && is_word(&volume.name, "._-")).then(|| Thing { kind: Kind::Volume, id: volume.name.clone(), name: volume.name.clone(), bytes: size, image: None });
            Entry { name: volume.name, detail: String::new(), bytes: size, is_in_use, can_go: false, thing, image: None }
        }).collect()),
    })
}

/// Letters and numbers, with some signs inside. Never something Docker could read as an option.
fn is_word(text: &str, signs: &str) -> bool {
    text.starts_with(|first: char| first.is_ascii_alphanumeric()) && text.chars().all(|sign| sign.is_ascii_alphanumeric() || signs.contains(sign))
}

#[derive(Deserialize)]
struct Answer { images: Option<Vec<Image>>, builds: Option<Vec<Build>>, containers: Option<Vec<Container>>, volumes: Option<Vec<Volume>> }

// A field that is missing is no reason to stop. It only cannot be picked then.
#[derive(Default, Deserialize)]
#[serde(rename_all = "PascalCase", default)]
struct Container { #[serde(rename = "ID")] id: String, names: String, status: String, size: String }

#[derive(Default, Deserialize)]
#[serde(rename_all = "PascalCase", default)]
struct Volume { name: String, links: String, size: String }

#[derive(Deserialize)]
#[serde(rename_all = "PascalCase")]
struct Image {
    #[serde(rename = "ID")]
    id: String,
    repository: String,
    tag: String,
    containers: String,
    unique_size: String,
    #[serde(default)]
    created_since: String,
}

#[derive(Deserialize)]
#[serde(rename_all = "PascalCase")]
struct Build {
    size: String,
    in_use: String,
    shared: String,
    #[serde(default)]
    description: String,
    #[serde(default)]
    cache_type: String,
    #[serde(default)]
    last_used_since: String,
}

impl Build {
    fn can_go(&self) -> bool { self.in_use == "false" && self.shared == "false" }
}

fn list(run: Run) -> Option<String> {
    let format = r#"{"images":{{json .Images}},"builds":{{json .BuildCache}},"containers":{{json .Containers}},"volumes":{{json .Volumes}}}"#;
    run(&["system", "df", "--verbose", "--format", format], READING)
}

fn usage(run: Run) -> Option<Usage> { usage_in(&list(run)?, run) }

fn usage_in(text: &str, run: Run) -> Option<Usage> {
    let mut usage = read(text)?;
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
    let build_cache = answer.builds.unwrap_or_default().iter().filter(|build| build.can_go())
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

/// One thing the user picked by name.
pub fn delete(thing: &Thing) -> Outcome { on_this_pc(|run| delete_with(thing, run)).unwrap_or(Outcome::Skipped { reason: Reason::DockerClosed }) }

fn delete_with(thing: &Thing, run: Run) -> Outcome {
    let Some(before) = contents_with(run) else { return Outcome::Skipped { reason: Reason::DockerClosed } };
    // Also when only its size is another: then something wrote in it.
    if !before.things().any(|found| found == thing) { return Outcome::Skipped { reason: Reason::ChangedSinceScan } }
    // Never --force, and no --volumes: Docker refuses what is in use, and a container's volumes stay.
    let word = match thing.kind { Kind::Container => "container", Kind::Volume => "volume", Kind::Image => "image" };
    run(&[word, "rm", &thing.id], DELETING);
    match contents_with(run) {
        Some(after) if !after.things().any(|found| found.kind == thing.kind && found.id == thing.id) => {
            let is_shared = thing.image.is_some() && after.images.iter().any(|image| image.image == thing.image);
            Outcome::Done { freed: if is_shared { 0 } else { thing.bytes.unwrap_or(0) }, note: Some(Note::InsideDocker) }
        }
        _ => Outcome::Failed { reason: Reason::DockerRefused },
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::cell::RefCell;

    fn id(digit: char) -> String { format!("sha256:{}", digit.to_string().repeat(64)) }

    /// Answers like Docker does, and notes what it was asked.
    struct Fake { asked: RefCell<Vec<Vec<String>>>, images: RefCell<Vec<(char, &'static str)>>, builds: RefCell<Vec<(&'static str, bool, bool)>>, containers: RefCell<String>, volumes: RefCell<String>, is_running: bool, refuses: bool }

    impl Fake {
        fn new() -> Fake {
            Fake {
                asked: RefCell::default(), is_running: true, refuses: false,
                images: RefCell::new(vec![('a', "<none>"), ('b', "<none>"), ('c', "<none>"), ('d', "shop")]),
                builds: RefCell::new(vec![("1.5GB", false, false), ("500MB", false, false), ("2GB", true, false), ("3GB", false, true)]),
                containers: RefCell::new(r#"{"ID":"aaaaaaaaaaaa","Names":"web","Status":"Up 3 hours","Size":"1.2kB (virtual 98MB)"},{"ID":"bbbbbbbbbbbb","Names":"old","Status":"Exited (0) 3 days ago","Size":"5MB (virtual 98MB)"}"#.into()),
                volumes: RefCell::new(r#"{"Name":"database","Links":"1","Size":"3GB"},{"Name":"unknown","Links":"N/A","Size":"N/A"},{},{"Name":"spare","Links":"0","Size":"2GB"},{"Name":"-f","Links":"0","Size":"1GB"}"#.into()),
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
                    let (containers, volumes) = (self.containers.borrow(), self.volumes.borrow());
                    Some(format!("{{\"images\":[{}],\"builds\":[{}],\"containers\":[{containers}],\"volumes\":[{volumes}]}}\n", images.join(","), builds.join(",")))
                }
                // c was fetched by its digest.
                ("image", "inspect") => Some(words[4..].iter().map(|word| if *word == id('c') { format!("{word} [] [\"postgres@{}\"]\n", id('9')) } else { format!("{word} [] []\n") }).collect()),
                ("builder", "prune") => { if !self.refuses { self.builds.borrow_mut().retain(|(_, used, shared)| *used || *shared) } Some(String::new()) }
                ("image", "rm") => { if !self.refuses { self.images.borrow_mut().retain(|(key, name)| !words.contains(&id(*key).as_str()) && !words.contains(&format!("{name}:latest").as_str())) } Some(String::new()) }
                ("container" | "volume", "rm") => {
                    let list = if words[0] == "volume" { &self.volumes } else { &self.containers };
                    let left: Vec<String> = list.borrow().split("},").map(|one| format!("{}}}", one.trim_end_matches('}'))).filter(|one| self.refuses || !one.contains(&format!("\"{}\"", words[2]))).collect();
                    *list.borrow_mut() = left.join(",");
                    Some(String::new())
                }
                _ => None,
            }
        }

        fn clean(&self, part: Part) -> Outcome { clean_with(part, &|words, _| self.run(words)) }
        fn contents(&self) -> Option<Contents> { contents_with(&|words, _| self.run(words)) }
        fn delete(&self, thing: &Thing) -> Outcome { delete_with(thing, &|words, _| self.run(words)) }
        fn left(&self) -> String { self.images.borrow().iter().map(|(key, _)| *key).collect() }
    }

    #[test]
    fn finds_what_docker_can_miss() {
        let docker = Fake::new();
        assert_eq!(docker.contents().unwrap().parts(), [(Part::BuildCache, 2_000_000_000), (Part::Images, 800_000_000)]);
    }

    #[test]
    fn cleans_only_the_part_that_was_picked() {
        let docker = Fake::new();
        assert_eq!(docker.clean(Part::BuildCache), Outcome::Done { freed: 2_000_000_000, note: Some(Note::InsideDocker) });
        assert!(docker.builds.borrow().len() == 2 && docker.left() == "abcd");
        assert_eq!(docker.clean(Part::Images), Outcome::Done { freed: 800_000_000, note: Some(Note::InsideDocker) });
        assert_eq!(docker.left(), "bcd");
        // Two that read and two that delete. Never one for volumes or containers by itself, and no image by force.
        let asked = docker.asked.borrow();
        assert!(asked.iter().all(|words| matches!((words[0].as_str(), words[1].as_str()), ("system", "df") | ("image", "inspect" | "rm") | ("builder", "prune"))));
        assert!(!asked.iter().any(|words| words[0] == "image" && words.iter().any(|word| word == "-f" || word == "--force")));
    }

    #[test]
    fn says_when_docker_did_nothing() {
        let docker = Fake { refuses: true, ..Fake::new() };
        assert_eq!(docker.clean(Part::Images), Outcome::Failed { reason: Reason::DockerRefused });
        let docker = Fake { is_running: false, ..Fake::new() };
        assert_eq!(docker.clean(Part::BuildCache), Outcome::Skipped { reason: Reason::DockerClosed });
    }

    #[test]
    fn looks_inside_docker() {
        let docker = Fake::new();
        let found = docker.contents().unwrap();
        assert_eq!(found.builds.iter().map(|build| build.can_go).collect::<Vec<_>>(), [false, false, true, true]);
        // a has no name and no user; b is used, c was fetched by its digest and d has a name.
        assert!(found.images.len() == 4 && found.images.iter().filter(|image| image.can_go).count() == 1 && found.images[3].name == "shop:latest");
        assert_eq!(found.containers.iter().map(|one| (one.name.as_str(), one.is_in_use, one.bytes)).collect::<Vec<_>>(), [("old", false, Some(5_000_000)), ("web", true, Some(1200))]);
        assert!(found.volumes.len() == 5 && found.volumes[0].bytes == Some(3_000_000_000) && !found.volumes.iter().any(|volume| volume.can_go));
    }

    #[test]
    fn offers_only_what_nothing_uses() {
        let docker = Fake::new();
        let found = docker.contents().unwrap();
        // Not what runs, not what Docker is unsure about, and not a name that reads like an option.
        // The nameless one goes with the old images; b is used, and c was fetched by its digest.
        let mut ids: Vec<String> = found.things().map(|thing| thing.id.clone()).collect();
        ids.sort();
        assert_eq!(ids, ["bbbbbbbbbbbb".to_string(), id('c'), "shop:latest".into(), "spare".into()]);
        for status in ["Up 3 hours (Paused)", "Restarting (1) 5 seconds ago", "Removal In Progress", ""] {
            *docker.containers.borrow_mut() = format!(r#"{{"ID":"bbbbbbbbbbbb","Names":"old","Status":"{status}","Size":"5MB"}}"#);
            assert!(docker.contents().unwrap().containers[0].thing.is_none(), "{status}");
        }
    }

    #[test]
    fn deletes_exactly_what_was_picked() {
        let docker = Fake::new();
        let found = docker.contents().unwrap();
        for (name, freed) in [("old", 5_000_000), ("spare", 2_000_000_000), ("shop:latest", 800_000_000)] {
            assert_eq!(docker.delete(found.things().find(|thing| thing.name == name).unwrap()), Outcome::Done { freed, note: Some(Note::InsideDocker) }, "{name}");
        }
        // Three commands, each with one name, and none by force.
        let asked: Vec<String> = docker.asked.borrow().iter().filter(|words| words[1] == "rm").map(|words| words.join(" ")).collect();
        assert_eq!(asked, ["container rm bbbbbbbbbbbb", "volume rm spare", "image rm shop:latest"]);
        assert!(docker.left() == "abc" && docker.volumes.borrow().contains("database") && docker.containers.borrow().contains("web"));
        assert_eq!(docker.delete(found.things().find(|thing| thing.name == "spare").unwrap()), Outcome::Skipped { reason: Reason::ChangedSinceScan });
    }

    #[test]
    fn keeps_a_volume_that_changed() {
        let docker = Fake { refuses: true, ..Fake::new() };
        let found = docker.contents().unwrap();
        let volume = found.things().find(|thing| thing.kind == Kind::Volume).unwrap();
        assert_eq!(docker.delete(volume), Outcome::Failed { reason: Reason::DockerRefused });
        for now in [r#"{"Name":"spare","Links":"1","Size":"2GB"}"#, r#"{"Name":"spare","Links":"0","Size":"2.4GB"}"#] {
            *docker.volumes.borrow_mut() = now.into();
            assert_eq!(docker.delete(volume), Outcome::Skipped { reason: Reason::ChangedSinceScan });
        }
        assert_eq!(docker.asked.borrow().iter().filter(|words| words[0] == "volume").count(), 1);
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
