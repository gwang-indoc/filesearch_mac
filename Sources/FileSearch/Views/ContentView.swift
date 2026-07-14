import SwiftUI

struct ContentView: View {
    @StateObject private var viewModel = FileBrowserViewModel()

    var body: some View {
        NavigationSplitView {
            SidebarView(viewModel: viewModel)
                .navigationSplitViewColumnWidth(min: 170, ideal: 210, max: 300)
        } detail: {
            VStack(spacing: 0) {
                PathBarView(viewModel: viewModel)
                Divider()
                if viewModel.isSearchActive {
                    SearchResultsView(viewModel: viewModel)
                } else {
                    FileTableView(viewModel: viewModel)
                }
                Divider()
                StatusBarView(viewModel: viewModel)
            }
        }
        .navigationTitle(currentTitle)
        .searchable(
            text: $viewModel.searchText,
            placement: .toolbar,
            prompt: "在当前文件夹中搜索文件名"
        )
        .onChange(of: viewModel.searchText) {
            viewModel.updateSearch()
        }
        .toolbar { toolbarContent }
        .alert("出错了", isPresented: errorPresented) {
            Button("好", role: .cancel) {}
        } message: {
            Text(viewModel.errorMessage ?? "")
        }
        .alert("重命名", isPresented: renamePresented) {
            TextField("新名称", text: $viewModel.renameText)
            Button("重命名") { viewModel.performRename() }
            Button("取消", role: .cancel) { viewModel.renameTarget = nil }
        } message: {
            Text("输入「\(viewModel.renameTarget?.name ?? "")」的新名称")
        }
        .alert("新建文件夹", isPresented: $viewModel.showingNewFolder) {
            TextField("文件夹名称", text: $viewModel.newFolderName)
            Button("创建") { viewModel.performCreateFolder() }
            Button("取消", role: .cancel) {}
        }
        .frame(minWidth: 880, minHeight: 540)
    }

    private var currentTitle: String {
        let name = viewModel.currentURL.lastPathComponent
        return name.isEmpty ? "Macintosh HD" : name
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItemGroup(placement: .navigation) {
            Button {
                viewModel.goBack()
            } label: {
                Image(systemName: "chevron.left")
            }
            .disabled(!viewModel.canGoBack)
            .help("后退")

            Button {
                viewModel.goForward()
            } label: {
                Image(systemName: "chevron.right")
            }
            .disabled(!viewModel.canGoForward)
            .help("前进")

            Button {
                viewModel.goUp()
            } label: {
                Image(systemName: "chevron.up")
            }
            .disabled(!viewModel.canGoUp)
            .help("上一级")
        }

        ToolbarItemGroup {
            Button {
                viewModel.promptNewFolder()
            } label: {
                Image(systemName: "folder.badge.plus")
            }
            .help("新建文件夹")

            Button {
                viewModel.refresh()
            } label: {
                Image(systemName: "arrow.clockwise")
            }
            .help("刷新")

            Menu {
                Toggle("显示隐藏文件", isOn: $viewModel.showHidden)
            } label: {
                Image(systemName: "ellipsis.circle")
            }
            .help("更多选项")
        }
    }

    private var errorPresented: Binding<Bool> {
        Binding(
            get: { viewModel.errorMessage != nil },
            set: { if !$0 { viewModel.errorMessage = nil } }
        )
    }

    private var renamePresented: Binding<Bool> {
        Binding(
            get: { viewModel.renameTarget != nil },
            set: { if !$0 { viewModel.renameTarget = nil } }
        )
    }
}
