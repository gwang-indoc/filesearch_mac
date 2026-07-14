import SwiftUI

/// Windows 资源管理器风格的面包屑地址栏，点击任意一级即可跳转
struct PathBarView: View {
    @ObservedObject var viewModel: FileBrowserViewModel

    private struct Crumb: Identifiable {
        let url: URL
        let name: String
        var id: String { url.path }
    }

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 2) {
                let crumbs = self.crumbs
                ForEach(Array(crumbs.enumerated()), id: \.element.id) { index, crumb in
                    Button {
                        viewModel.navigate(to: crumb.url)
                    } label: {
                        HStack(spacing: 4) {
                            if index == 0 {
                                Image(systemName: "internaldrive")
                                    .foregroundStyle(.secondary)
                            }
                            Text(crumb.name)
                        }
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(index == crumbs.count - 1 ? .primary : .secondary)

                    if index < crumbs.count - 1 {
                        Image(systemName: "chevron.right")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
        }
        .frame(height: 30)
    }

    private var crumbs: [Crumb] {
        var url = viewModel.currentURL.standardizedFileURL
        var list: [Crumb] = []
        while true {
            let name = url.path == "/" ? "Macintosh HD" : url.lastPathComponent
            list.append(Crumb(url: url, name: name))
            if url.path == "/" { break }
            url = url.deletingLastPathComponent()
        }
        return list.reversed()
    }
}
