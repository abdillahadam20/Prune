import AppKit
import Foundation
import Observation
import PruneCore

/// What the Clean screen shows.
enum CleanPart: Hashable {
    case all, finished, developer, apps
}

enum Section: String, CaseIterable, Identifiable {
    case overview, clean, optimize, uninstall, diskMap, work, git
    var id: Self { self }

    var title: String {
        switch self {
        case .overview: tr("Home", "Beranda")
        case .work: tr("Work", "Pekerjaan")
        case .git: "Git"
        case .clean: tr("Clean", "Bersihkan")
        case .optimize: tr("Optimize", "Optimalkan")
        case .uninstall: "Uninstall"
        case .diskMap: tr("Disk map", "Jelajah disk")
        }
    }

    var symbol: String {
        switch self {
        case .overview: "house"
        case .work: "arrow.triangle.branch"
        case .git: "point.3.connected.trianglepath.dotted"
        case .clean: "trash"
        case .optimize: "memorychip"
        case .uninstall: "xmark.app"
        case .diskMap: "square.split.2x2"
        }
    }
}

/// What a scan is busy with, in order.
enum ScanStep: Int, CaseIterable {
    case projects, sizes, apps, hiddenFolders

    var name: String {
        switch self {
        case .projects: tr("Projects", "Proyek")
        case .sizes: tr("Sizes", "Ukuran")
        case .apps: tr("Apps", "App")
        case .hiddenFolders: tr("Hidden folders", "Folder tersembunyi")
        }
    }

    var title: String {
        switch self {
        case .projects: tr("Looking for projects and folders…", "Mencari proyek dan folder…")
        case .sizes: tr("Measuring sizes…", "Menghitung ukuran…")
        case .apps: tr("Checking apps…", "Memeriksa app…")
        case .hiddenFolders: tr("Measuring hidden folders…", "Mengukur folder tersembunyi…")
        }
    }
}

@MainActor
@Observable
final class AppState {
    /// `swift run PruneApp -section work` opens straight on one screen.
    var section: Section = Section(rawValue: UserDefaults.standard.string(forKey: "section") ?? "") ?? .overview

    var language = Language.current {
        didSet {
            Language.current = language
            UserDefaults.standard.set(language.rawValue, forKey: "language")
        }
    }

    var appearance = Appearance.light {
        didSet {
            appearance.apply()
            UserDefaults.standard.set(appearance.rawValue, forKey: "appearance")
        }
    }

    /// A see-through window, light or dark.
    var isGlass = Glass.isOn {
        didSet {
            Glass.isOn = isGlass
            UserDefaults.standard.set(isGlass, forKey: Glass.key)
        }
    }

    /// Whether the user was asked about the glass look yet.
    private(set) var glassOffer = GlassOffer.Step(rawValue: UserDefaults.standard.string(forKey: "glassOffer") ?? "") ?? .ask {
        didSet { UserDefaults.standard.set(glassOffer.rawValue, forKey: "glassOffer") }
    }
    /// On Home, and not on the very first visit: that one has the tour.
    var offersGlass: Bool {
        hasStarted && section == .overview && glassOffer != .done && tour == nil && !isFirstVisit && !isScanningSystem
    }

    func answerGlass(_ isYes: Bool) {
        glassOffer = glassOffer == .ask && isYes ? .trying : .done
        if isGlass != isYes { isGlass = isYes }
    }

    /// Whoever finds the switch in the settings need not be asked any more.
    func chooseGlass(_ isOn: Bool) {
        glassOffer = .done
        isGlass = isOn
    }

    let updates = UpdateState()

    /// Work that must not be cut off, or that a question would get in the way of.
    var isBusy: Bool { isRunningPlan || git.running != nil }
    var isOccupied: Bool {
        isBusy || isScanningSystem || tour != nil || isGivingFeedback || NSApplication.shared.windows.contains { $0.attachedSheet != nil }
    }
    /// Nobody is looking, and opening Prune again would lose nothing.
    var isAway: Bool { !NSApplication.shared.isActive && !isOccupied && !hasPicked && !git.hasDraft }

    /// Lights and snow around Christmas and New Year, until the user turns them off.
    var dressesUp = UserDefaults.standard.object(forKey: "dressesUp") as? Bool ?? true {
        didSet { UserDefaults.standard.set(dressesUp, forKey: "dressesUp") }
    }
    var season: Season? { dressesUp ? Season.on(Date()) : nil }

    init() {
        appearance = .saved
        // didSet does not run here, so set both.
        if let saved = UserDefaults.standard.string(forKey: "language").flatMap(Language.init) {
            Language.current = saved
            language = saved
        }
        chosenRoots = (UserDefaults.standard.stringArray(forKey: "workFolders") ?? []).map { URL(fileURLWithPath: $0) }
        searchesHome = UserDefaults.standard.object(forKey: "searchesHome") as? Bool ?? true
        showsPullRequests = UserDefaults.standard.bool(forKey: "showsPullRequests")
        declinedPullRequests = UserDefaults.standard.bool(forKey: "declinedPullRequests")
        hasStarted = UserDefaults.standard.bool(forKey: "hasStarted")
        finished = (UserDefaults.standard.dictionary(forKey: "finishedFolders") as? [String: Date]) ?? [:]
    }

    /// Path of the task whose page is open on the Work screen.
    var openedWork: String?

    /// The row whose contents are open on the Clean screen.
    var openedClean: String?
    /// The page with everything Docker holds.
    var opensDocker = false
    var cleanPart = CleanPart.all

    /// Goes to where something in the plan lives.
    func open(_ item: PlanItem) {
        switch item.target {
        case .cache:
            go(to: .clean)
            openedClean = item.id
        case .docker, .dockerThing:
            go(to: .clean)
            opensDocker = true
        case .worktree(let work), .task(let work): open(work)
        case .folder(let folder): open(folder)
        case .file(let file):
            go(to: .work)
            browser.open(file.url.deletingLastPathComponent())
        case .app: go(to: .optimize)
        case .uninstall: go(to: .uninstall)
        }
    }

    func openFinishedTasks() {
        go(to: .clean)
        cleanPart = .finished
    }

    func open(_ item: WorkItem) {
        openedWork = item.worktree.path
        browser.close()
        section = .work
    }

    func open(_ folder: FolderWork) {
        openedWork = nil
        section = .work
        browser.open(folder.url)
    }

    func go(to section: Section) {
        dismissResults()
        openedWork = nil
        openedDiskFolder = nil
        openedClean = nil
        opensDocker = false
        cleanPart = .all
        browser.close()
        if section == .git, git.repo == nil, let first = gitRepos.first { git.open(repo: first, folder: first) }
        self.section = section
    }

    let browser = FolderBrowser()

    /// Folders to look through: the usual places, unless the user said not to look there, and the ones they chose.
    var places: [URL] {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let usual = searchesHome ? ["Downloads", "Documents", "Desktop"].map { home.appendingPathComponent($0) } : []
        return usual + chosenRoots.filter { root in !usual.contains { $0.path == root.path } }
    }

    /// Recently used folders that are not under git.
    private(set) var folders: [FolderWork] = []

    // MARK: First start

    /// False until the user said on the welcome screen where Prune may look.
    private(set) var hasStarted = false {
        didSet { UserDefaults.standard.set(hasStarted, forKey: "hasStarted") }
    }
    private var isFirstScan = false
    private var isFirstVisit = false

    /// With folders, work is looked for only there.
    func start(with folders: [URL] = []) {
        chosenRoots = folders.map(\.standardizedFileURL)
        searchesHome = folders.isEmpty
        isFirstScan = true
        isFirstVisit = true
        hasStarted = true
    }

    /// The scan on launch. The first one ever shows every step.
    func scanOnLaunch() async {
        guard hasStarted else { return }
        guard isFirstScan else { return await scanWork() }
        isFirstScan = false
        await scanSystem()
        // Not over a screen the user went to meanwhile.
        if section == .overview { showTour(.menu) }
    }

    /// Set while the tour runs.
    private(set) var tour: TourStop?

    /// The next stop of the tour, or the end of it.
    func showTour(_ stop: TourStop?) {
        tour = stop
        let section = stop?.section ?? .overview
        if self.section != section || openedWork != nil || !browser.path.isEmpty { go(to: section) }
    }

    // MARK: Folders the user chose

    /// False when work is looked for only in the chosen folders.
    private(set) var searchesHome = true {
        didSet { UserDefaults.standard.set(searchesHome, forKey: "searchesHome") }
    }

    func setSearchesHome(_ searches: Bool) async {
        searchesHome = searches
        await rescanWork()
    }

    /// Waits for a running scan, which still used the old folders.
    private func rescanWork() async {
        while isScanningWork { try? await Task.sleep(for: .milliseconds(300)) }
        await scanWork()
    }

    /// Folders to check on the Work screen. Empty means Desktop, Documents and Downloads.
    private(set) var chosenRoots: [URL] = [] {
        didSet { UserDefaults.standard.set(chosenRoots.map(\.path), forKey: "workFolders") }
    }
    /// What was found in them; a root is missing while it is being read.
    private(set) var chosen: [URL: ChosenFolder] = [:]

    /// When the user called a folder finished. A change after that puts it back in progress.
    private var finished: [String: Date] = [:] {
        didSet { UserDefaults.standard.set(finished, forKey: "finishedFolders") }
    }

    func choose(_ urls: [URL]) async {
        let new = urls.map(\.standardizedFileURL).filter { !chosenRoots.contains($0) }
        guard !new.isEmpty else { return }
        chosenRoots += new
        await refreshChosen(new)
        // A disk outside the home folder brings projects the last scan has not seen.
        let known = Set((work?.items ?? []).map(\.worktree.path))
        guard chosenRepos.contains(where: { !known.contains($0.worktree.path) }) else { return }
        await rescanWork()
    }

    func stopChecking(_ root: URL) {
        chosenRoots.removeAll { $0 == root }
        chosen[root] = nil
        // Its tasks came from this folder alone.
        if !searchesHome { Task { await rescanWork() } }
    }

    func folderWork(at url: URL) -> FolderWork? { allFolders.first { $0.url.path == url.path } }

    private func refreshChosen(_ roots: [URL], known: [WorkItem] = []) async {
        for root in roots {
            let found = await FolderScanner.scan(chosen: root, known: known)
            // It may have been taken off the list in the meantime.
            if chosenRoots.contains(root) { chosen[root] = found }
        }
    }

    /// Plain folders on the Work screen, wherever they come from.
    var allFolders: [FolderWork] { chosenRoots.isEmpty ? folders : chosenRoots.flatMap { chosen[$0]?.folders ?? [] } }
    var activeFolders: [FolderWork] { allFolders.filter { progress(of: $0) == .active } }
    var chosenRepos: [WorkItem] { chosenRoots.flatMap { chosen[$0]?.repos ?? [] } }

    func progress(of folder: FolderWork) -> FolderProgress {
        if let date = finished[folder.url.path], folder.latest.changedAt <= date { return .finished }
        return folder.files.isEmpty ? .untouched : .active
    }

    func setFinished(_ folder: FolderWork, _ isFinished: Bool) {
        finished[folder.url.path] = isFinished ? Date() : nil
    }

    var isGivingFeedback = false

    // MARK: Git

    let git = GitState()

    /// Git projects, the one with the newest commit first.
    var gitRepos: [URL] {
        guard let work else { return [] }
        let newest = Dictionary(grouping: work.items, by: \.repo).mapValues { $0.compactMap(\.lastCommit).max() ?? .distantPast }
        return work.repos.sorted { (newest[$0] ?? .distantPast, $1.path) > (newest[$1] ?? .distantPast, $0.path) }
    }

    /// On the changes when there are any, or else on the task's last commit.
    func openGit(_ item: WorkItem) {
        git.open(repo: item.repo, folder: URL(fileURLWithPath: item.worktree.path),
                 tab: item.uncommittedFiles == 0 ? .history : .changes, commit: item.worktree.head)
        section = .git
    }

    // MARK: Pull requests

    /// Off until the user turns it on, because it asks GitHub again after every scan.
    private(set) var showsPullRequests = false {
        didSet { UserDefaults.standard.set(showsPullRequests, forKey: "showsPullRequests") }
    }
    private(set) var isLoadingPullRequests = false
    private(set) var pullRequestProblem: PullRequestScan.Problem?
    /// The user's own pull requests in every project; nil until the first answer, and after turning off.
    private(set) var ownPullRequests: [OwnPullRequest]?

    /// True when at least one project in the list is on GitHub, so the offer makes sense.
    private(set) var hasGitHubTasks = false

    /// The user turned it down once; the offer does not come back.
    private(set) var declinedPullRequests = false {
        didSet { UserDefaults.standard.set(declinedPullRequests, forKey: "declinedPullRequests") }
    }

    func declinePullRequests() { declinedPullRequests = true }

    func setShowsPullRequests(_ shows: Bool) async {
        // Any choice counts, so the offer never comes back after the user made one.
        declinedPullRequests = true
        showsPullRequests = shows
        pullRequestProblem = nil
        if shows {
            await loadPullRequests()
        } else {
            ownPullRequests = nil
            attach([:])
        }
    }

    private func loadPullRequests() async {
        guard showsPullRequests, !isLoadingPullRequests else { return }
        isLoadingPullRequests = true
        async let scan = PullRequestScanner.scan(work?.items ?? [])
        async let own = PullRequestScanner.own()
        let (found, mine) = await (scan, own)
        isLoadingPullRequests = false
        // It may have been turned off in the meantime.
        guard showsPullRequests else { return }
        pullRequestProblem = found.problem ?? mine.problem
        attach(found.found)
        // With a problem in the answer, the last list stands; a list that did come back is shown even when another account failed.
        if let own = mine.found { ownPullRequests = own }
    }

    private func attach(_ found: [String: PullRequest]) {
        guard var scan = work else { return }
        for index in scan.items.indices { scan.items[index].pullRequest = found[scan.items[index].worktree.path] }
        work = scan
    }

    // MARK: Disk map

    /// Nil until the user asks for it: measuring takes a while and nothing else needs it.
    private(set) var diskMap: [DiskFolder]?
    private(set) var isMappingDisk = false
    /// Path of the folder whose page is open on the Disk map screen.
    var openedDiskFolder: String?

    func mapDisk() async {
        guard !isMappingDisk else { return }
        isMappingDisk = true
        if scanStep == nil { scanStep = .hiddenFolders }
        diskMap = await DiskMapScanner.scan()
        isMappingDisk = false
        if scanStep == .hiddenFolders { scanStep = nil }
    }

    /// The startup disk first.
    private(set) var volumes: [Volume] = []
    /// The disk shown on the Disk map screen; nil for the startup disk.
    private(set) var pickedVolume: Volume?
    /// Maps of the other disks, by where they are mounted. Kept until Prune closes or the user scans again.
    private(set) var otherMaps: [String: [DiskFolder]] = [:]
    private var mappingVolumes: Set<String> = []

    var shownMap: [DiskFolder]? { pickedVolume.map { otherMaps[$0.id] } ?? diskMap }
    var isMappingShown: Bool { pickedVolume.map { mappingVolumes.contains($0.id) } ?? isMappingDisk }
    /// Where the paths on the shown map start.
    var mapRoot: URL { pickedVolume?.url ?? FileManager.default.homeDirectoryForCurrentUser }

    func mapPath(_ path: String) -> String { (pickedVolume.map { $0.url.path + "/" } ?? "~/") + path }

    /// Another disk is measured right away, because picking it is asking for it.
    func pick(_ volume: Volume) {
        openedDiskFolder = nil
        pickedVolume = volume.isStartup ? nil : volume
        if !volume.isStartup, otherMaps[volume.id] == nil { Task { await map(volume) } }
    }

    func mapShown() async {
        if let pickedVolume { await map(pickedVolume) } else { await mapDisk() }
    }

    private func map(_ volume: Volume) async {
        guard mappingVolumes.insert(volume.id).inserted else { return }
        let found = await DiskMapScanner.scan(disk: volume.url)
        mappingVolumes.remove(volume.id)
        // It may have been taken out in the meantime.
        if volumes.contains(where: { $0.id == volume.id }) { otherMaps[volume.id] = found }
    }

    /// What this Mac is; nil until it is read once.
    private(set) var device: DeviceInfo?
    /// By where the disk is mounted. Without an entry the disk said nothing.
    private(set) var diskHealth: [String: DiskHealth] = [:]
    private var askedHealth: Set<String> = []

    /// Once for every disk that shows up: it takes a moment, and it does not change by the minute.
    private func readHealth() async {
        let mounted = Set(volumes.map(\.id))
        askedHealth.formIntersection(mounted)
        diskHealth = diskHealth.filter { mounted.contains($0.key) }
        for volume in volumes where askedHealth.insert(volume.id).inserted {
            diskHealth[volume.id] = await Task.detached(priority: .utility) { DeviceScanner.health(of: volume.url) }.value
        }
    }

    private func refreshVolumes() async {
        volumes = await Task.detached(priority: .utility) { VolumeScanner.scan() }.value
        let mounted = Set(volumes.map(\.id))
        otherMaps = otherMaps.filter { mounted.contains($0.key) }
        if let picked = pickedVolume, !mounted.contains(picked.id) {
            openedDiskFolder = nil
            pickedVolume = nil
        }
    }

    func watchVolumes() async {
        device = DeviceScanner.scan()
        while !Task.isCancelled {
            await refreshVolumes()
            await readHealth()
            try? await Task.sleep(for: .seconds(10))
        }
    }

    // MARK: Git tasks

    /// Last finished worktree scan; nil until the first one completes.
    private(set) var work: WorkScan?
    private(set) var isScanningWork = false
    /// When the last scan was complete, sizes and apps included.
    private(set) var scannedAt: Date?
    private(set) var scanStep: ScanStep?

    /// The user asked for a full scan; Home shows it step by step.
    private(set) var isScanningSystem = false

    /// Everything Prune can look at, in one go. Only reads.
    func scanSystem() async {
        guard scanStep == nil, !isScanningSystem, !isRunningPlan else { return }
        isScanningSystem = true
        await scanWork()
        await mapDisk()
        // Long enough to read the results before the score comes back.
        try? await Task.sleep(for: .seconds(2))
        isScanningSystem = false
    }

    /// Worktrees made for a task, without each repo's own folder.
    var openWork: [WorkItem] { work?.items.filter { !$0.worktree.isMain } ?? [] }

    /// The folder picked on the Work screen, such as ~/Sites. Nil shows all of them.
    var workFolder: String?

    /// Folders that hold projects with open tasks or running servers, the one with the most tasks first.
    var workFolders: [WorkFolder] {
        Dictionary(grouping: work?.items ?? [], by: { $0.repo.deletingLastPathComponent().path })
            .map { WorkFolder(path: $0, items: $1.filter { !$0.worktree.isMain }, servers: $1.reduce(0) { $0 + $1.servers.count }) }
            .filter { !$0.items.isEmpty || $0.servers > 0 }
            .sorted { ($1.items.count, $0.path) < ($0.items.count, $1.path) }
    }

    private func isShown(_ item: WorkItem) -> Bool { workFolder == nil || item.repo.deletingLastPathComponent().path == workFolder }

    /// Tasks in the picked folder.
    var shownWork: [WorkItem] { openWork.filter(isShown) }

    /// Projects in the picked folder that are still on a branch that is merged.
    var projectsOnMergedBranch: [WorkItem] { (work?.items ?? []).filter { isShown($0) && $0.branchToReturnTo != nil } }

    /// Servers in the picked folder, each with the task or project it works in.
    var shownServers: [(server: RunningServer, item: WorkItem)] {
        (work?.items ?? []).filter(isShown).flatMap { item in item.servers.map { ($0, item) } }.sorted { $0.0.ports[0] < $1.0.ports[0] }
    }

    /// When the state of the tasks was last read.
    private(set) var checkedAt: Date?

    private var workRoots: [URL] { (searchesHome ? [FileManager.default.homeDirectoryForCurrentUser] : []) + chosenRoots }

    /// Only what is going on in the tasks. The sizes stay from the last full scan, so this takes seconds.
    func checkWork() async {
        guard canRunPlan else { return }
        isScanningWork = true
        var scan = await WorkScanner.scan(roots: workRoots)
        let known = Dictionary((work?.items ?? []).map { ($0.worktree.path, $0.pullRequest) }) { first, _ in first }
        for index in scan.items.indices { scan.items[index].pullRequest = known[scan.items[index].worktree.path] ?? nil }
        take(scan)
        let new = scan.items.filter { $0.state != .missing && storage?.worktrees[$0.worktree.path] == nil }.map { URL(fileURLWithPath: $0.worktree.path) }
        if storage != nil, !new.isEmpty {
            for (path, bytes) in await StorageScanner.sizes(of: new) { storage?.worktrees[path] = bytes }
        }
        isScanningWork = false
        await loadPullRequests()
    }

    private func take(_ scan: WorkScan) {
        work = scan
        checkedAt = Date()
        if let workFolder, !workFolders.contains(where: { $0.path == workFolder }) { self.workFolder = nil }
    }

    /// Servers that are being stopped, and what came of it when that did not work.
    private(set) var stoppingServers: Set<String> = []
    private(set) var serverProblems: [String: String] = [:]

    /// Only the dialog that named the server calls this.
    func stop(_ server: RunningServer) async {
        guard stoppingServers.insert(server.id).inserted else { return }
        serverProblems[server.id] = nil
        let outcome = await Task.detached(priority: .userInitiated) { await ServerStopper.stop(server) }.value
        stoppingServers.remove(server.id)
        switch outcome {
        case .skipped(.alreadyClosed), .done: break
        case .skipped(.stillOpen): serverProblems[server.id] = tr("It did not stop. Stop it where it was started, such as the terminal or Claude.", "Belum mau berhenti. Hentikan dari tempat menyalakannya, misalnya terminal atau Claude.")
        case .skipped(let reason), .failed(let reason): serverProblems[server.id] = reason.text.prefix(1).uppercased() + reason.text.dropFirst() + "."
        }
        await checkWork()
        // Started again means another pid, so the words go to the one that is there now.
        if let problem = serverProblems[server.id], let now = shownServers.map(\.server).first(where: { !Set($0.ports).isDisjoint(with: server.ports) }) { serverProblems = [now.id: problem] }
    }

    /// Merged worktrees with nothing unsaved.
    var doneWork: [WorkItem] { openWork.filter { $0.category() == .done } }

    /// Sizes from the last scan; nil until the first one completes.
    private(set) var storage: StorageScan?

    var doneWorkSize: Int64 { doneWork.reduce(0) { $0 + (storage?.worktrees[$1.worktree.path] ?? 0) } }

    /// Everything Docker holds. Nil when it is not running.
    private(set) var dockerContents: DockerContents?

    /// What Docker can miss.
    var docker: [DockerItem] { dockerContents?.items ?? [] }

    /// Containers, volumes and images the user may pick. Never ticked for them.
    var dockerThings: [PlanItem] {
        guard let dockerContents else { return [] }
        return DockerThing.Kind.allCases.flatMap { dockerContents.entries($0) }.compactMap(\.thing).map(planItem)
    }

    func planItem(_ thing: DockerThing) -> PlanItem { PlanItem(target: .dockerThing(thing), bytes: thing.bytes ?? 0) }

    private(set) var isReadingDocker = false

    func readDocker() async {
        guard !isReadingDocker, !isRunningPlan else { return }
        isReadingDocker = true
        dockerContents = await Task.detached(priority: .userInitiated) { DockerScanner.contents() }.value
        isReadingDocker = false
    }

    /// Everything on the Bersihkan screen: finished worktrees, caches and Docker.
    var cleanable: Int64? { storage.map { doneWorkSize + $0.cacheTotal + docker.reduce(0) { $0 + $1.bytes } } }

    // MARK: Plan

    /// Rows the user unticked. Everything on the Bersihkan screen is safe, so it starts ticked.
    private var unticked: Set<String> = []
    /// Apps to quit or uninstall start unticked: only the user knows which ones still matter.
    private var tickedApps: Set<String> = []
    /// What Prune ticks by itself comes back after a scan; the user's own choices do not.
    private var hasPicked: Bool { !unticked.isEmpty || !tickedApps.isEmpty || !browser.ticked.isEmpty }
    private(set) var isRunningPlan = false
    /// Shown in the plan panel until dismissed.
    private(set) var planResults: [PlanResult]?
    /// Measured, not added up: other apps go on using memory and disk meanwhile.
    private(set) var planChange: UsageChange?

    var cleanItems: [PlanItem] {
        guard let storage else { return [] }
        return doneWork.map { PlanItem(target: .worktree($0), bytes: storage.worktrees[$0.worktree.path] ?? 0) }
            + storage.caches.map { PlanItem(target: .cache($0.kind), bytes: $0.bytes) }
            + docker.map { PlanItem(target: .docker($0.part), bytes: $0.bytes) }
    }

    var appItems: [PlanItem] {
        (apps ?? []).filter { $0.program == nil }.map { PlanItem(target: .app($0), bytes: $0.inMemory) }
    }

    /// Apps in the Applications folders, biggest first; nil until the first scan completes.
    private(set) var installed: [InstalledApp]?

    var rareApps: [InstalledApp] { (installed ?? []).filter { $0.isRare() } }

    var uninstallItems: [PlanItem] {
        (installed ?? []).filter { $0.blocker == nil }.map { PlanItem(target: .uninstall($0), bytes: $0.bytes) }
    }

    /// Work that is not finished. What a program uses or git locked cannot be picked.
    var ownItems: [PlanItem] {
        openWork.filter { $0.category() != .done && $0.canBeRemoved }.map(planItem) + allFolders.map(planItem)
    }

    func planItem(_ item: WorkItem) -> PlanItem {
        PlanItem(target: item.category() == .done ? .worktree(item) : .task(item), bytes: storage?.worktrees[item.worktree.path] ?? 0)
    }

    func planItem(_ folder: FolderWork) -> PlanItem { PlanItem(target: .folder(folder), bytes: folder.bytes) }

    func planItem(_ entry: FolderEntry) -> PlanItem { PlanItem(target: .file(entry), bytes: entry.bytes) }

    /// Files and folders ticked while looking through a folder, except those that already go along with something else.
    var fileItems: [PlanItem] {
        let ticked = browser.ticked.values.sorted { $0.bytes == $1.bytes ? $0.id < $1.id : $0.bytes > $1.bytes }
        guard !ticked.isEmpty else { return [] }
        let picked = allFolders.filter { isPlanned(planItem($0)) }
        let whole = picked.filter { !$0.isLoose }.map(\.url.path) + ticked.filter { $0.kind == .folder }.map(\.id)
        let loose = Set(picked.filter(\.isLoose).map(\.url.path))
        return ticked.filter { entry in
            !whole.contains { entry.id.hasPrefix($0 + "/") } && !picked.contains { !$0.isLoose && $0.url.path == entry.id }
                && !(entry.kind != .folder && loose.contains(entry.url.deletingLastPathComponent().path))
        }.map(planItem)
    }

    var planItems: [PlanItem] { (cleanItems + dockerThings + ownItems + appItems + uninstallItems).filter(isPlanned) + fileItems }

    func isPlanned(_ item: PlanItem) -> Bool {
        if case .app(let app) = item.target { return app.program == nil && tickedApps.contains(item.id) }
        if case .file(let entry) = item.target { return browser.isTicked(entry) }
        return item.startsTicked ? !unticked.contains(item.id) : tickedApps.contains(item.id)
    }

    func toggle(_ item: PlanItem) {
        dismissResults()
        if case .file(let entry) = item.target {
            browser.toggle(entry)
        } else if !item.startsTicked {
            if tickedApps.remove(item.id) == nil { tickedApps.insert(item.id) }
        } else if unticked.remove(item.id) == nil { unticked.insert(item.id) }
    }

    func tick(_ entries: [FolderEntry], _ isTicked: Bool) {
        dismissResults()
        browser.set(entries, isTicked)
    }

    /// An old result would hide the button for what is ticked now.
    func dismissResults() { planResults = nil; planChange = nil }

    /// The full scan decides what may go, so nothing runs before it is done.
    var canRunPlan: Bool { !isRunningPlan && !isScanningWork && !isLoadingPullRequests }

    /// Quits apps and deletes for good. Only a PlanQuestion calls this, with exactly the items and files it named.
    /// `way` is for work that is not finished. The rest has only one way to go.
    func runPlan(_ items: [PlanItem], _ way: Remover.Way) async {
        guard canRunPlan else { return }
        isRunningPlan = true
        planResults = nil
        planChange = nil
        let before = SystemScanner.usage()
        let openApps = OpenApps.names()
        // Together, because one app may sit waiting for an answer from the user.
        var outcomes: [String: ActionOutcome] = [:]
        await withTaskGroup(of: (String, ActionOutcome).self) { group in
            for item in items {
                guard case .app(let app) = item.target else { continue }
                group.addTask { (item.id, await AppQuitter.quit(app)) }
            }
            for await (id, outcome) in group { outcomes[id] = outcome }
        }
        // Before the caches, so an app's cache goes to the Trash with it.
        // Copies before the file they are a copy of, which has to be there for them to go.
        let copies = items.filter(\.isCopy)
        // A container holds on to its image and its volumes, so it goes first.
        let things = items.filter { $0.dockerThing != nil }.sorted { ($0.dockerThing?.kind.rawValue ?? 0) < ($1.dockerThing?.kind.rawValue ?? 0) }
        for item in items.filter(\.isUninstall) + items.filter(\.isCleanup) + things + copies + items.filter({ $0.isOwnWork && !$0.isCopy }) {
            outcomes[item.id] = await Task.detached(priority: .userInitiated) {
                switch item.target {
                case .worktree(let work): Cleaner.removeWorktree(work)
                case .task(let work): Remover.remove(work, way)
                case .folder(let folder): Remover.remove(folder, way)
                case .file(let entry): Remover.remove(entry, way)
                case .cache(let kind): Cleaner.clean(kind, openApps: openApps)
                case .docker(let part): DockerCleaner.clean(part)
                case .dockerThing(let thing): DockerCleaner.delete(thing)
                case .uninstall(let app): await Uninstaller.quitAndUninstall(app)
                case .app: .skipped(.offLimits)
                }
            }.value
            if let outcome = outcomes[item.id] { takeOffLists(item, outcome) }
        }
        // macOS needs a moment to take the memory back.
        try? await Task.sleep(for: .seconds(1.5))
        if let before, let after = SystemScanner.usage() { planChange = UsageChange(before: before, after: after) }
        planResults = items.compactMap { item in outcomes[item.id].map { PlanResult(item: item, outcome: $0, isInTrash: (item.isUninstall && !item.isDeletedByHomebrew) || (item.isOwnWork && way == .trash)) } }
        // What else was ticked stays ticked.
        tickedApps.subtract(items.map(\.id))
        isRunningPlan = false
        // Sizes on the map are old now.
        if diskMap != nil { Task { await mapDisk() } }
        await refreshApps()
        await scanWork()
        await browser.readAgain()
    }

    /// The full scan after a plan takes a while. Until it is done, what is gone must not look like it is still there.
    private func takeOffLists(_ item: PlanItem, _ outcome: ActionOutcome) {
        guard case .done(let freed, let note) = outcome else { return }
        switch item.target {
        case .worktree(let gone), .task(let gone):
            work?.items.removeAll { $0.worktree.path == gone.worktree.path }
            storage?.worktrees[gone.worktree.path] = nil
        case .folder(let gone):
            let isGone = { (folder: FolderWork) in folder.url == gone.url && folder.isLoose == gone.isLoose }
            folders.removeAll(where: isGone)
            for root in chosen.keys { chosen[root]?.folders.removeAll(where: isGone) }
        case .file(let entry): browser.remove(entry)
        case .cache(let kind): storage?.cleaned(kind, freed: freed, isComplete: note == nil)
        case .docker(let part): dockerContents?.remove(part)
        case .dockerThing(let thing): dockerContents?.remove(thing)
        case .uninstall(let app): installed?.removeAll { $0.url == app.url }
        case .app: break
        }
    }

    // MARK: Startup

    /// What starts with the Mac; nil until it is read.
    private(set) var startupItems: [StartupItem]?

    func readStartupItems() async {
        startupItems = await Task.detached(priority: .userInitiated) { StartupScanner.scan() }.value
    }

    // MARK: Memory

    private(set) var usage: SystemUsage?
    private(set) var memoryHistory: [MemorySample] = []
    /// From 0 to 1 over all cores. Starts at the second reading.
    private(set) var cpuHistory: [CPUSample] = []

    /// Apps with a Dock icon, biggest first; nil until the first reading.
    private(set) var apps: [OpenApp]?
    private let activity = AppActivity()

    var idleApps: [OpenApp] { (apps ?? []).filter(isIdle) }

    func isIdle(_ app: OpenApp) -> Bool {
        app.program == nil && activity.idleTime(of: app.pid, launchedAt: app.launchedAt) >= AppActivity.idleAfter
    }

    func useDescription(of app: OpenApp) -> String {
        if let program = app.program { return tr("running ", "menjalankan ") + ProgramName.friendly(program) }
        if activity.isInFront(app.pid) { return tr("in use now", "sedang dipakai") }
        let minutes = Int(activity.idleTime(of: app.pid, launchedAt: app.launchedAt) / 60)
        let length = minutes >= 60 ? "\(minutes / 60) \(tr("h", "jam"))" : "\(minutes) \(tr("min", "menit"))"
        if activity.lastUse(of: app.pid) != nil { return minutes < 1 ? tr("used just now", "baru saja dipakai") : tr("not used for \(length)", "tidak dipakai \(length)") }
        return minutes < 1 ? tr("just started tracking", "baru mulai dicatat") : tr("not used for \(length)", "belum dipakai \(length) ini")
    }

    private func refreshApps() async {
        apps = await Task.detached(priority: .utility) { AppScanner.openApps() }.value
    }

    func watchApps() async {
        while !Task.isCancelled {
            await refreshApps()
            try? await Task.sleep(for: .seconds(6))
        }
    }

    /// Runs until the window closes; the owning view's task cancels it.
    func watchUsage() async {
        var lastTicks = SystemScanner.cpuTicks()
        while !Task.isCancelled {
            usage = SystemScanner.usage()
            let ticks = SystemScanner.cpuTicks()
            if let ticks, let lastTicks, let load = ticks.load(since: lastTicks) {
                let now = Date()
                cpuHistory.append(CPUSample(date: now, load: load))
                cpuHistory.removeAll { now.timeIntervalSince($0.date) > MemoryChart.window }
            }
            lastTicks = ticks
            if let usage {
                let now = Date()
                memoryHistory.append(MemorySample(date: now, used: usage.memoryUsed))
                memoryHistory.removeAll { now.timeIntervalSince($0.date) > MemoryChart.window }
            }
            try? await Task.sleep(for: .seconds(2))
        }
    }

    func scanWork() async {
        guard !isScanningWork else { return }
        isScanningWork = true
        scanStep = .projects
        defer { isScanningWork = false; scanStep = nil }
        let scan = await WorkScanner.scan(roots: workRoots)
        folders = searchesHome ? await FolderScanner.scan(repos: scan.repos) : []
        take(scan)
        // Whether the offer is worth showing: at least one project on GitHub. The answer comes in later.
        let repos = Set(openWork.map(\.repo))
        Task.detached(priority: .utility) { [weak self] in
            let onGitHub = repos.contains(where: PullRequestScanner.isOnGitHub)
            await MainActor.run { self?.hasGitHubTasks = onGitHub }
        }
        Task { await loadPullRequests() }
        await refreshChosen(chosenRoots, known: scan.items)
        // Sizes take longer, so the list is already on screen while they are measured.
        scanStep = .sizes
        async let found = Task.detached(priority: .utility) { DockerScanner.contents() }.value
        storage = await StorageScanner.scan(scan, openApps: OpenApps.names())
        dockerContents = await found
        scanStep = .apps
        installed = await InstalledAppScanner.scan()
        scannedAt = Date()
    }
}
