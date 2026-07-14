import SwiftUI
import UniformTypeIdentifiers

/// 搜索结果表格：多一列「所在位置」，双击文件夹可进入，右键可定位
struct SearchResultsView: View {
    @ObservedObject var viewModel: FileBrowserViewModel

    var body: some View {
        Table(viewModel.searchResults, selection: $viewModel.selection, sortOrder: $viewModel.sortOrder) {
            TableColumn("名称", value: \.name) { item in
                FileNameCell(item: item)
            }
            .width(min: 200)

            TableColumn("所在位置", value: \.parentPathString) { item in
                Text(item.parentPathString)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .help(item.parentPathString)
            }
            .width(min: 180)

            TableColumn("修改日期", value: \.dateModified) { item in
                Text(item.dateString)
                    .foregroundStyle(.secondary)
            }
            .width(min: 130, ideal: 150)

            TableColumn("大小", value: \.size) { item in
                Text(item.sizeString)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .width(min: 70, ideal: 90)
        }
        .contextMenu(forSelectionType: FileItem.ID.self) { ids in
            FileContextMenu(viewModel: viewModel, ids: ids, inSearch: true)
        } primaryAction: { ids in
            viewModel.openSelection(ids)
        }
        .onDeleteCommand {
            viewModel.trash(viewModel.selection)
        }
        .onCopyCommand {
            viewModel.copyProviders(cut: false)
        }
        .onCutCommand {
            viewModel.copyProviders(cut: true)
        }
        .overlay {
            if viewModel.searchResults.isEmpty && !viewModel.isSearching {
                ContentUnavailableView(
                    "未找到「\(viewModel.searchText)」",
                    systemImage: "magnifyingglass",
                    description: Text("没有文件名包含该关键词，试试其他词或到更上层的文件夹搜索")
                )
            }
        }
    }
}
