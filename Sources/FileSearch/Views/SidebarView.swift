import SwiftUI

struct SidebarPlace: Identifiable, Hashable {
    let name: String
    let icon: String
    let url: URL

    var id: String { url.path }
}

struct SidebarView: View {
    @ObservedObject var viewModel: FileBrowserViewModel

    private let favorites: [SidebarPlace]
    private let volumes: [SidebarPlace]

    init(viewModel: FileBrowserViewModel) {
        self.viewModel = viewModel
        self.favorites = Self.buildFavorites()
        self.volumes = Self.buildVolumes()
    }

    var body: some View {
        List(selection: selectionBinding) {
            Section("个人收藏") {
                ForEach(favorites) { place in
                    Label(place.name, systemImage: place.icon)
                        .tag(place.url)
                }
            }
            Section("位置") {
                ForEach(volumes) { place in
                    Label(place.name, systemImage: place.icon)
                        .tag(place.url)
                }
            }
        }
        .listStyle(.sidebar)
    }

    private var selectionBinding: Binding<URL?> {
        Binding(
            get: { viewModel.currentURL },
            set: { if let url = $0 { viewModel.navigate(to: url) } }
        )
    }

    private static func buildFavorites() -> [SidebarPlace] {
        let fm = FileManager.default
        let home = fm.homeDirectoryForCurrentUser

        var places: [SidebarPlace] = [
            SidebarPlace(name: home.lastPathComponent, icon: "house", url: home.standardizedFileURL)
        ]
        let wellKnown: [(FileManager.SearchPathDirectory, String, String)] = [
            (.desktopDirectory, "桌面", "menubar.dock.rectangle"),
            (.documentDirectory, "文稿", "doc"),
            (.downloadsDirectory, "下载", "arrow.down.circle"),
            (.picturesDirectory, "图片", "photo"),
            (.moviesDirectory, "影片", "film"),
            (.musicDirectory, "音乐", "music.note"),
        ]
        for (directory, name, icon) in wellKnown {
            if let url = fm.urls(for: directory, in: .userDomainMask).first,
               fm.fileExists(atPath: url.path) {
                places.append(SidebarPlace(name: name, icon: icon, url: url.standardizedFileURL))
            }
        }
        places.append(SidebarPlace(name: "应用程序", icon: "square.grid.3x3", url: URL(fileURLWithPath: "/Applications")))
        return places
    }

    private static func buildVolumes() -> [SidebarPlace] {
        let urls = FileManager.default.mountedVolumeURLs(
            includingResourceValuesForKeys: [.volumeNameKey],
            options: [.skipHiddenVolumes]
        ) ?? []
        return urls.map { url in
            let name = (try? url.resourceValues(forKeys: [.volumeNameKey]))?.volumeName
                ?? (url.path == "/" ? "Macintosh HD" : url.lastPathComponent)
            let icon = url.path == "/" ? "internaldrive" : "externaldrive"
            return SidebarPlace(name: name, icon: icon, url: url.standardizedFileURL)
        }
    }
}
