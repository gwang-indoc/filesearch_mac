import AppKit
import UniformTypeIdentifiers

struct FileItem: Identifiable, Hashable {
    static let resourceKeys: [URLResourceKey] = [
        .isDirectoryKey, .isPackageKey, .fileSizeKey, .contentModificationDateKey,
    ]

    let url: URL
    let name: String
    /// 可进入浏览的目录。包（.app 等）按文件对待，双击直接打开。
    let isDirectory: Bool
    let size: Int64
    let dateModified: Date
    let kind: String

    var id: String { url.path }

    init?(url: URL) {
        guard let values = try? url.resourceValues(forKeys: Set(Self.resourceKeys)) else { return nil }
        self.url = url
        self.name = url.lastPathComponent
        let isPackage = values.isPackage ?? false
        self.isDirectory = (values.isDirectory ?? false) && !isPackage
        self.size = Int64(values.fileSize ?? 0)
        self.dateModified = values.contentModificationDate ?? .distantPast
        self.kind = isDirectory ? "文件夹" : FileKindCache.kind(forExtension: url.pathExtension)
    }

    var icon: NSImage {
        NSWorkspace.shared.icon(forFile: url.path)
    }

    var sizeString: String {
        isDirectory ? "—" : Self.byteFormatter.string(fromByteCount: size)
    }

    var dateString: String {
        dateModified == .distantPast ? "—" : Self.dateFormatter.string(from: dateModified)
    }

    /// 所在文件夹路径（用于搜索结果展示），家目录缩写为 ~
    var parentPathString: String {
        (url.deletingLastPathComponent().path as NSString).abbreviatingWithTildeInPath
    }

    private static let byteFormatter: ByteCountFormatter = {
        let f = ByteCountFormatter()
        f.countStyle = .file
        return f
    }()

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .short
        return f
    }()
}

/// 类型描述查询走 Launch Services，按扩展名缓存；搜索在后台线程构造 FileItem，需加锁。
enum FileKindCache {
    private static let lock = NSLock()
    private static var cache: [String: String] = [:]

    static func kind(forExtension ext: String) -> String {
        let key = ext.lowercased()
        lock.lock()
        defer { lock.unlock() }
        if let cached = cache[key] { return cached }
        let kind: String
        if key.isEmpty {
            kind = "文件"
        } else {
            kind = UTType(filenameExtension: key)?.localizedDescription ?? "\(key.uppercased()) 文件"
        }
        cache[key] = kind
        return kind
    }
}
