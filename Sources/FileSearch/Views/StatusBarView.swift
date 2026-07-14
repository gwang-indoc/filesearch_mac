import SwiftUI

struct StatusBarView: View {
    @ObservedObject var viewModel: FileBrowserViewModel

    var body: some View {
        HStack(spacing: 12) {
            if viewModel.isSearchActive {
                if viewModel.isSearching {
                    ProgressView()
                        .controlSize(.small)
                    Text("正在搜索…已扫描 \(viewModel.searchScanned) 项")
                        .foregroundStyle(.secondary)
                }
                Text("找到 \(viewModel.searchResults.count) 个结果\(viewModel.searchHitLimit ? "（已达上限，仅显示前 \(viewModel.searchResults.count) 个）" : "")")
            } else {
                Text("\(viewModel.items.count) 个项目")
            }

            if !viewModel.selection.isEmpty {
                Text("已选中 \(viewModel.selection.count) 项")
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Text((viewModel.currentURL.path as NSString).abbreviatingWithTildeInPath)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.middle)
        }
        .font(.callout)
        .padding(.horizontal, 12)
        .padding(.vertical, 5)
    }
}
