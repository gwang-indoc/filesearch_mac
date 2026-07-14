import SwiftUI
import UniformTypeIdentifiers

/// 当前文件夹内容的多列表格视图
struct FileTableView: View {
    @ObservedObject var viewModel: FileBrowserViewModel

    var body: some View {
        Table(viewModel.items, selection: $viewModel.selection, sortOrder: $viewModel.sortOrder) {
            TableColumn("名称", value: \.name) { item in
                FileNameCell(item: item)
            }
            .width(min: 220)

            TableColumn("修改日期", value: \.dateModified) { item in
                Text(item.dateString)
                    .foregroundStyle(.secondary)
            }
            .width(min: 130, ideal: 150)

            TableColumn("类型", value: \.kind) { item in
                Text(item.kind)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .width(min: 90, ideal: 120)

            TableColumn("大小", value: \.size) { item in
                Text(item.sizeString)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .width(min: 70, ideal: 90)
        }
        .contextMenu(forSelectionType: FileItem.ID.self) { ids in
            FileContextMenu(viewModel: viewModel, ids: ids, inSearch: false)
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
        .onPasteCommand(of: [.fileURL]) { _ in
            viewModel.paste()
        }
        .overlay {
            if viewModel.items.isEmpty {
                Text("此文件夹为空")
                    .font(.title3)
                    .foregroundStyle(.tertiary)
            }
        }
    }
}

struct FileNameCell: View {
    let item: FileItem

    var body: some View {
        HStack(spacing: 6) {
            Image(nsImage: item.icon)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: 16, height: 16)
            Text(item.name)
                .lineLimit(1)
                .truncationMode(.middle)
        }
    }
}

/// 文件右键菜单，浏览与搜索结果两种表格共用
struct FileContextMenu: View {
    @ObservedObject var viewModel: FileBrowserViewModel
    let ids: Set<FileItem.ID>
    let inSearch: Bool

    var body: some View {
        if ids.isEmpty {
            Button("粘贴") { viewModel.paste() }
                .disabled(!viewModel.canPaste)
            Button("新建文件夹") { viewModel.promptNewFolder() }
            Divider()
            Button("刷新") { viewModel.refresh() }
        } else {
            Button("打开") { viewModel.openSelection(ids) }
            if inSearch && ids.count == 1 {
                Button("在文件夹中显示") { viewModel.revealInBrowser(ids) }
            }
            Button("在访达中显示") { viewModel.revealInFinder(ids) }
            Divider()
            Button("拷贝") { viewModel.copy(ids, cut: false) }
            Button("剪切") { viewModel.copy(ids, cut: true) }
            if !inSearch {
                Button("粘贴") { viewModel.paste() }
                    .disabled(!viewModel.canPaste)
            }
            Button("移动到…") { viewModel.moveViaPanel(ids) }
            Divider()
            if ids.count == 1 {
                Button("重命名…") { viewModel.beginRename(ids) }
            }
            Button("放入废纸篓", role: .destructive) { viewModel.trash(ids) }
        }
    }
}
