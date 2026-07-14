import AppKit
import SwiftUI
import UniformTypeIdentifiers

@MainActor
final class FileBrowserViewModel: ObservableObject {
    @Published private(set) var currentURL: URL
    @Published var items: [FileItem] = []
    @Published var selection = Set<FileItem.ID>()
    @Published var sortOrder: [KeyPathComparator<FileItem>] = [
        KeyPathComparator(\FileItem.name, comparator: .localizedStandard)
    ] {
        didSet { applySort() }
    }

    // MARK: 搜索状态
    @Published var searchText = ""
    @Published var searchResults: [FileItem] = []
    @Published var isSearching = false
    @Published var searchScanned = 0
    @Published var searchHitLimit = false

    @Published var showHidden = false {
        didSet { refresh() }
    }
    @Published var errorMessage: String?

    // MARK: 重命名 / 新建文件夹对话框状态
    @Published var renameTarget: FileItem?
    @Published var renameText = ""
    @Published var showingNewFolder = false
    @Published var newFolderName = "未命名文件夹"

    private var backStack: [URL] = []
    private var forwardStack: [URL] = []
    /// 「剪切」标记的路径集合；粘贴时若与剪贴板内容一致则执行移动
    private var cutPaths: Set<String> = []
    private var searchTask: Task<Void, Never>?

    private static let searchResultLimit = 2000

    var canGoBack: Bool { !backStack.isEmpty }
    var canGoForward: Bool { !forwardStack.isEmpty }
    var canGoUp: Bool { currentURL.standardizedFileURL.path != "/" }
    var isSearchActive: Bool { !searchText.isEmpty }

    var canPaste: Bool {
        NSPasteboard.general.canReadObject(forClasses: [NSURL.self], options: nil)
    }

    init(startURL: URL = FileManager.default.homeDirectoryForCurrentUser) {
        currentURL = startURL.standardizedFileURL
        loadDirectory()
    }

    // MARK: - 导航

    func navigate(to url: URL) {
        let target = url.standardizedFileURL
        guard target != currentURL else { return }
        backStack.append(currentURL)
        forwardStack.removeAll()
        currentURL = target
        clearSearch()
        loadDirectory()
    }

    func goBack() {
        guard let url = backStack.popLast() else { return }
        forwardStack.append(currentURL)
        currentURL = url
        clearSearch()
        loadDirectory()
    }

    func goForward() {
        guard let url = forwardStack.popLast() else { return }
        backStack.append(currentURL)
        currentURL = url
        clearSearch()
        loadDirectory()
    }

    func goUp() {
        guard canGoUp else { return }
        navigate(to: currentURL.deletingLastPathComponent())
    }

    func refresh() {
        loadDirectory()
    }

    private func loadDirectory() {
        selection.removeAll()
        var options: FileManager.DirectoryEnumerationOptions = []
        if !showHidden { options.insert(.skipsHiddenFiles) }
        do {
            let urls = try FileManager.default.contentsOfDirectory(
                at: currentURL,
                includingPropertiesForKeys: FileItem.resourceKeys,
                options: options
            )
            items = urls.compactMap { FileItem(url: $0) }
            applySort()
        } catch {
            items = []
            errorMessage = "无法读取文件夹：\(error.localizedDescription)"
        }
    }

    /// 文件夹始终排在前面（资源管理器风格），其余按表头排序
    private func applySort() {
        let comparators = sortOrder
        let sorter: (FileItem, FileItem) -> Bool = { a, b in
            if a.isDirectory != b.isDirectory { return a.isDirectory }
            for comparator in comparators {
                switch comparator.compare(a, b) {
                case .orderedAscending: return true
                case .orderedDescending: return false
                case .orderedSame: continue
                }
            }
            return a.name.localizedStandardCompare(b.name) == .orderedAscending
        }
        items.sort(by: sorter)
        if !searchResults.isEmpty { searchResults.sort(by: sorter) }
    }

    // MARK: - 搜索

    func updateSearch() {
        searchTask?.cancel()
        searchResults = []
        searchScanned = 0
        searchHitLimit = false
        guard !searchText.isEmpty else {
            isSearching = false
            return
        }
        isSearching = true

        let query = searchText
        let root = currentURL
        let includeHidden = showHidden
        let limit = Self.searchResultLimit

        searchTask = Task.detached(priority: .userInitiated) {
            // 防抖：输入停顿后再开始扫描
            try? await Task.sleep(for: .milliseconds(200))
            if Task.isCancelled { return }

            var options: FileManager.DirectoryEnumerationOptions = [.skipsPackageDescendants]
            if !includeHidden { options.insert(.skipsHiddenFiles) }
            guard let enumerator = FileManager.default.enumerator(
                at: root,
                includingPropertiesForKeys: FileItem.resourceKeys,
                options: options,
                errorHandler: { _, _ in true }  // 无权限的子目录直接跳过
            ) else {
                await MainActor.run { self.isSearching = false }
                return
            }

            var batch: [FileItem] = []
            var scanned = 0
            var found = 0
            var lastFlush = Date()

            while let url = enumerator.nextObject() as? URL {
                if Task.isCancelled { return }
                scanned += 1
                if url.lastPathComponent.localizedCaseInsensitiveContains(query),
                   let item = FileItem(url: url) {
                    batch.append(item)
                    found += 1
                    if found >= limit { break }
                }
                // 每 150ms 批量刷新一次界面，边扫边出结果
                if Date().timeIntervalSince(lastFlush) > 0.15 {
                    lastFlush = Date()
                    let flush = batch
                    let progress = scanned
                    batch = []
                    await MainActor.run {
                        guard !Task.isCancelled else { return }
                        self.searchResults.append(contentsOf: flush)
                        self.searchScanned = progress
                    }
                }
            }

            let finalBatch = batch
            let finalScanned = scanned
            let hitLimit = found >= limit
            await MainActor.run {
                guard !Task.isCancelled else { return }
                self.searchResults.append(contentsOf: finalBatch)
                self.searchScanned = finalScanned
                self.searchHitLimit = hitLimit
                self.isSearching = false
            }
        }
    }

    private func clearSearch() {
        searchTask?.cancel()
        searchTask = nil
        searchText = ""
        searchResults = []
        searchScanned = 0
        searchHitLimit = false
        isSearching = false
    }

    /// 从搜索结果跳转到文件所在文件夹并选中它
    func revealInBrowser(_ ids: Set<FileItem.ID>) {
        guard let item = items(for: ids).first else { return }
        let parent = item.url.deletingLastPathComponent()
        clearSearch()
        if parent.standardizedFileURL != currentURL {
            navigate(to: parent)
        }
        selection = [item.id]
    }

    // MARK: - 选中项

    private var displaySource: [FileItem] {
        isSearchActive ? searchResults : items
    }

    func items(for ids: Set<FileItem.ID>) -> [FileItem] {
        displaySource.filter { ids.contains($0.id) }
    }

    // MARK: - 打开

    func openSelection(_ ids: Set<FileItem.ID>) {
        let targets = items(for: ids)
        if targets.count == 1, let only = targets.first, only.isDirectory {
            navigate(to: only.url)
        } else {
            targets.forEach { NSWorkspace.shared.open($0.url) }
        }
    }

    func revealInFinder(_ ids: Set<FileItem.ID>) {
        let urls = items(for: ids).map(\.url)
        guard !urls.isEmpty else { return }
        NSWorkspace.shared.activateFileViewerSelecting(urls)
    }

    // MARK: - 拷贝 / 剪切 / 粘贴

    func copy(_ ids: Set<FileItem.ID>, cut: Bool) {
        let urls = items(for: ids).map(\.url)
        guard !urls.isEmpty else { return }
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.writeObjects(urls as [NSURL])
        cutPaths = cut ? Set(urls.map(\.path)) : []
    }

    /// ⌘C/⌘X 走系统 Edit 菜单时的入口：由系统把返回的 provider 写入剪贴板
    func copyProviders(cut: Bool) -> [NSItemProvider] {
        let urls = items(for: selection).map(\.url)
        cutPaths = cut ? Set(urls.map(\.path)) : []
        return urls.map { NSItemProvider(object: $0 as NSURL) }
    }

    func paste() {
        let pasteboard = NSPasteboard.general
        guard let read = pasteboard.readObjects(forClasses: [NSURL.self], options: nil),
              let urls = read as? [URL], !urls.isEmpty else { return }

        let isMove = !cutPaths.isEmpty && cutPaths == Set(urls.map(\.path))
        var failures: [String] = []
        var pastedIDs = Set<FileItem.ID>()

        for src in urls {
            // 禁止把文件夹粘贴进它自己或其子目录
            if currentURL.path == src.path || currentURL.path.hasPrefix(src.path + "/") {
                failures.append("不能将「\(src.lastPathComponent)」\(isMove ? "移动" : "拷贝")到其自身内部")
                continue
            }
            if isMove && src.deletingLastPathComponent().standardizedFileURL == currentURL {
                continue  // 原地移动没有意义
            }
            let dest = Self.uniqueDestination(for: src.lastPathComponent, in: currentURL)
            do {
                if isMove {
                    try FileManager.default.moveItem(at: src, to: dest)
                } else {
                    try FileManager.default.copyItem(at: src, to: dest)
                }
                pastedIDs.insert(dest.path)
            } catch {
                failures.append("「\(src.lastPathComponent)」：\(error.localizedDescription)")
            }
        }

        if isMove {
            cutPaths = []
            pasteboard.clearContents()
        }
        refresh()
        selection = pastedIDs
        if !failures.isEmpty {
            errorMessage = failures.joined(separator: "\n")
        }
    }

    // MARK: - 移动

    func moveViaPanel(_ ids: Set<FileItem.ID>) {
        let targets = items(for: ids)
        guard !targets.isEmpty else { return }
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.prompt = "移动到此处"
        panel.message = "选择「\(targets.count) 个项目」的目标文件夹"
        guard panel.runModal() == .OK, let dest = panel.url else { return }
        move(targets, to: dest)
    }

    private func move(_ targets: [FileItem], to destination: URL) {
        var failures: [String] = []
        for item in targets {
            if destination.path == item.url.path || destination.path.hasPrefix(item.url.path + "/") {
                failures.append("不能将「\(item.name)」移动到其自身内部")
                continue
            }
            let dest = Self.uniqueDestination(for: item.name, in: destination)
            do {
                try FileManager.default.moveItem(at: item.url, to: dest)
            } catch {
                failures.append("「\(item.name)」：\(error.localizedDescription)")
            }
        }
        let movedIDs = Set(targets.map(\.id))
        searchResults.removeAll { movedIDs.contains($0.id) }
        selection.removeAll()
        refresh()
        if !failures.isEmpty {
            errorMessage = failures.joined(separator: "\n")
        }
    }

    // MARK: - 删除（放入废纸篓）

    func trash(_ ids: Set<FileItem.ID>) {
        let targets = items(for: ids)
        guard !targets.isEmpty else { return }
        var failures: [String] = []
        var trashedIDs = Set<FileItem.ID>()
        for item in targets {
            do {
                try FileManager.default.trashItem(at: item.url, resultingItemURL: nil)
                trashedIDs.insert(item.id)
            } catch {
                failures.append("「\(item.name)」：\(error.localizedDescription)")
            }
        }
        searchResults.removeAll { trashedIDs.contains($0.id) }
        selection.subtract(trashedIDs)
        refresh()
        if !failures.isEmpty {
            errorMessage = failures.joined(separator: "\n")
        }
    }

    // MARK: - 重命名

    func beginRename(_ ids: Set<FileItem.ID>) {
        guard let item = items(for: ids).first else { return }
        renameTarget = item
        renameText = item.name
    }

    func performRename() {
        guard let target = renameTarget else { return }
        renameTarget = nil
        let newName = renameText.trimmingCharacters(in: .whitespaces)
        guard !newName.isEmpty, newName != target.name else { return }
        guard !newName.contains("/") else {
            errorMessage = "名称不能包含「/」"
            return
        }
        let dest = target.url.deletingLastPathComponent().appendingPathComponent(newName)
        guard !FileManager.default.fileExists(atPath: dest.path) else {
            errorMessage = "已存在同名项目「\(newName)」"
            return
        }
        do {
            try FileManager.default.moveItem(at: target.url, to: dest)
            refresh()
            selection = [dest.path]
        } catch {
            errorMessage = "重命名失败：\(error.localizedDescription)"
        }
    }

    // MARK: - 新建文件夹

    func promptNewFolder() {
        newFolderName = "未命名文件夹"
        showingNewFolder = true
    }

    func performCreateFolder() {
        let name = newFolderName.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty, !name.contains("/") else {
            errorMessage = "文件夹名称无效"
            return
        }
        let dest = Self.uniqueDestination(for: name, in: currentURL)
        do {
            try FileManager.default.createDirectory(at: dest, withIntermediateDirectories: false)
            refresh()
            selection = [dest.path]
        } catch {
            errorMessage = "新建文件夹失败：\(error.localizedDescription)"
        }
    }

    // MARK: - 工具

    /// 目标已存在时自动追加序号：a.txt → a 2.txt
    static func uniqueDestination(for name: String, in directory: URL) -> URL {
        var dest = directory.appendingPathComponent(name)
        let ext = (name as NSString).pathExtension
        let base = (name as NSString).deletingPathExtension
        var index = 2
        while FileManager.default.fileExists(atPath: dest.path) {
            let candidate = ext.isEmpty ? "\(base) \(index)" : "\(base) \(index).\(ext)"
            dest = directory.appendingPathComponent(candidate)
            index += 1
        }
        return dest
    }
}
