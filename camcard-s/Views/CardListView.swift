import SwiftUI
import UIKit

/// 名片图片写入失败。
enum CardSaveError: LocalizedError {
    case imageWriteFailed

    var errorDescription: String? {
        "名片图片保存失败，请检查设备存储空间后重试。"
    }
}

/// 名片夹首页：仿名片全能王布局——大标题、搜索胶囊、标签筛选、缩略图列表、底部相机快捷入口。
struct CardListView: View {

    @Bindable var store: CardStore

    @State private var path: [BusinessCard] = []
    @State private var searchText: String = ""
    @State private var selectedTag: String?
    @State private var showScan = false
    @State private var scanSource: ScanInitialSource?
    @State private var showManualEntry = false
    /// 保存成功后待推送详情的名片；等全屏/弹层完全关闭后再 push，避免转场竞争。
    @State private var pendingSavedCard: BusinessCard?
    @State private var operationError: String?
    /// 用于“开始新名片库”前的二次确认。
    @State private var showStartFreshConfirmation = false

    var body: some View {
        NavigationStack(path: $path) {
            VStack(spacing: 0) {
                header
                searchBar
                tagFilterBar
                content
            }
            .background(BrandTheme.background)
            .toolbar(.hidden, for: .navigationBar)
            .safeAreaInset(edge: .bottom, spacing: 0) { bottomBar }
            .navigationDestination(for: BusinessCard.self) { card in
                CardDetailView(card: card, store: store)
            }
            .fullScreenCover(
                isPresented: $showScan,
                onDismiss: {
                    scanSource = nil
                    pushPendingCardIfNeeded()
                }
            ) {
                ScanFlowView(
                    startWith: scanSource,
                    onSave: { image, processedImage, rawText, fields in
                        try saveCard(
                            image: image,
                            processedImage: processedImage,
                            rawText: rawText,
                            fields: fields
                        )
                    },
                    onSaved: { card in
                        pendingSavedCard = card
                        showScan = false
                    }
                )
            }
            .sheet(isPresented: $showManualEntry, onDismiss: pushPendingCardIfNeeded) {
                NavigationStack {
                    CardCorrectionView(image: nil, rawText: "") { fields in
                        let card = try store.add(
                            BusinessCard(imagePath: nil, rawText: nil, fields: fields)
                        )
                        pendingSavedCard = card
                        showManualEntry = false
                    }
                }
            }
            .alert("操作失败", isPresented: operationErrorBinding) {
                Button("好", role: .cancel) { operationError = nil }
            } message: {
                Text(operationError ?? "")
            }
            .alert("数据读取失败", isPresented: readErrorAlertBinding) {
                if store.dataFileStatus == .backupFailed {
                    Button("重新尝试备份") { _ = store.retryBackup() }
                    Button("暂不处理", role: .cancel) { store.dismissDataReadWarning() }
                } else {
                    Button("备份后开始新名片库", role: .destructive) { showStartFreshConfirmation = true }
                    Button("暂不处理", role: .cancel) { store.dismissDataReadWarning() }
                }
            } message: {
                Text(readErrorAlertMessage)
            }
            .confirmationDialog(
                "开始新的名片库？",
                isPresented: $showStartFreshConfirmation,
                titleVisibility: .visible
            ) {
                Button("开始新名片库，保留备份", role: .destructive) {
                    store.startFreshLibraryAfterBackup()
                }
                Button("取消", role: .cancel) {}
            } message: {
                Text("旧数据文件已备份。开始新库后当前列表将被清空，之后新增名片才会写入磁盘。")
            }
        }
        .tint(BrandTheme.blue)
    }

    // MARK: - 顶部

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text("名片夹")
                    .font(.system(size: 30, weight: .bold))
                Text("\(store.cards.count) 张名片")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Menu {
                Button {
                    startScan(.camera)
                } label: {
                    Label("拍摄名片", systemImage: "camera")
                }
                Button {
                    startScan(.library)
                } label: {
                    Label("从相册导入", systemImage: "photo.on.rectangle")
                }
                Button {
                    showManualEntry = true
                } label: {
                    Label("手动输入", systemImage: "square.and.pencil")
                }
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(.primary)
                    .frame(width: 34, height: 34)
                    .background(Color.white)
                    .clipShape(Circle())
                    .shadow(color: .black.opacity(0.06), radius: 4, y: 2)
            }
            .accessibilityLabel("添加名片")
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 12)
    }

    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 15))
                .foregroundStyle(.secondary)

            TextField("搜索姓名、公司、电话、邮箱", text: $searchText)
                .font(.subheadline)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)

            if !searchText.isEmpty {
                Button {
                    searchText = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("清空搜索")
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
    }

    // MARK: - 标签筛选

    @ViewBuilder
    private var tagFilterBar: some View {
        if !store.allTags.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    tagChip("全部", selected: selectedTag == nil) { selectedTag = nil }
                    ForEach(store.allTags, id: \.self) { tag in
                        tagChip(tag, selected: selectedTag == tag) { selectedTag = tag }
                            .contextMenu {
                                Button(role: .destructive) {
                                    do {
                                        try store.removeTagGlobally(tag)
                                        if selectedTag == tag { selectedTag = nil }
                                    } catch {
                                        operationError = error.localizedDescription
                                    }
                                } label: {
                                    Label("删除标签“\(tag)”", systemImage: "trash")
                                }
                            }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 6)
            }
        }
    }

    private func tagChip(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 13, weight: selected ? .semibold : .regular))
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(selected ? BrandTheme.blue : Color.white)
                .foregroundStyle(selected ? .white : .primary)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    // MARK: - 主体

    private var visibleCards: [BusinessCard] {
        var result = store.search(keyword: searchText)
        if let selectedTag {
            result = result.filter { $0.tags.contains(selectedTag) }
        }
        return result
    }

    @ViewBuilder
    private var content: some View {
        if store.cards.isEmpty {
            emptyCardFolder
        } else if visibleCards.isEmpty {
            emptySearchResult
        } else {
            cardList(visibleCards)
        }
    }

    private var emptyCardFolder: some View {
        VStack(spacing: 18) {
            Spacer()

            ZStack {
                Circle()
                    .fill(BrandTheme.blue.opacity(0.08))
                    .frame(width: 120, height: 120)
                Image(systemName: "person.text.rectangle")
                    .font(.system(size: 46, weight: .light))
                    .foregroundStyle(BrandTheme.blue)
            }

            VStack(spacing: 6) {
                Text("还没有名片")
                    .font(.headline)
                Text("拍摄或导入第一张名片，开始管理你的联系人")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            VStack(spacing: 10) {
                Button {
                    startScan(.camera)
                } label: {
                    Label("拍摄名片", systemImage: "camera.fill")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 30)
                }
                .buttonStyle(.borderedProminent)
                .tint(BrandTheme.blue)
                .controlSize(.large)

                Button {
                    startScan(.library)
                } label: {
                    Label("从相册导入", systemImage: "photo.on.rectangle")
                        .font(.subheadline.weight(.medium))
                        .frame(maxWidth: .infinity, minHeight: 30)
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
            }
            .padding(.horizontal, 40)
            .padding(.top, 4)

            Spacer()
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding()
    }

    private var emptySearchResult: some View {
        VStack(spacing: 12) {
            Spacer()
            Image(systemName: "magnifyingglass")
                .font(.system(size: 42, weight: .light))
                .foregroundStyle(.tertiary)
            Text("没有找到匹配的名片")
                .font(.headline)
            Text("尝试调整关键词或检查拼写")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Spacer()
            Spacer()
        }
        .frame(maxWidth: .infinity)
        .multilineTextAlignment(.center)
        .padding()
    }

    private func cardList(_ cards: [BusinessCard]) -> some View {
        List {
            ForEach(cards) { card in
                NavigationLink(value: card) {
                    CardRowView(card: card)
                }
                .listRowBackground(Color.white)
                .listRowInsets(EdgeInsets(top: 2, leading: 16, bottom: 2, trailing: 16))
            }
            .onDelete { offsets in
                do {
                    try store.delete(at: offsets, in: cards)
                } catch {
                    operationError = error.localizedDescription
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: BrandTheme.cornerRadius, style: .continuous))
        .padding(.horizontal, 12)
        .padding(.top, 4)
    }

    // MARK: - 底部工具条

    private var bottomBar: some View {
        HStack {
            bottomBarButton(title: "相册", systemImage: "photo.on.rectangle") {
                startScan(.library)
            }

            Spacer()

            Button {
                startScan(.camera)
            } label: {
                Image(systemName: "camera.fill")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 58, height: 58)
                    .background(BrandTheme.blue)
                    .clipShape(Circle())
                    .shadow(color: BrandTheme.blue.opacity(0.35), radius: 10, y: 5)
            }
            .accessibilityLabel("拍照识别名片")

            Spacer()

            bottomBarButton(title: "新建", systemImage: "square.and.pencil") {
                showManualEntry = true
            }
        }
        .padding(.horizontal, 36)
        .padding(.top, 8)
        .padding(.bottom, 4)
        .background(Color.white.ignoresSafeArea(edges: .bottom))
        .overlay(alignment: .top) { Divider() }
    }

    private func bottomBarButton(title: String, systemImage: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 3) {
                Image(systemName: systemImage)
                    .font(.system(size: 18))
                Text(title)
                    .font(.system(size: 11))
            }
            .foregroundStyle(.secondary)
            .frame(width: 56)
        }
        .buttonStyle(.plain)
    }

    // MARK: - 保存与导航

    private func startScan(_ source: ScanInitialSource) {
        scanSource = source
        showScan = true
    }

    private func pushPendingCardIfNeeded() {
        guard let card = pendingSavedCard else { return }
        pendingSavedCard = nil
        path.append(card)
    }

    /// 图片落盘失败或数据层写入失败时抛出，由校正页提示用户，避免“保存成功”的假象。
    private func saveCard(
        image: UIImage,
        processedImage: UIImage?,
        rawText: String,
        fields: ContactFields
    ) throws -> BusinessCard {
        guard let originalPath = CardImageStore.save(image) else {
            throw CardSaveError.imageWriteFailed
        }

        var processedPath: String?
        if let processedImage {
            guard let savedPath = CardImageStore.save(processedImage) else {
                throw CardSaveError.imageWriteFailed
            }
            processedPath = savedPath
        }

        let card = BusinessCard(
            imagePath: originalPath,
            processedImagePath: processedPath,
            rawText: rawText.isEmpty ? nil : rawText,
            fields: fields
        )
        return try store.add(card)
    }

    // MARK: - 数据读取失败告警

    private var readErrorAlertBinding: Binding<Bool> {
        Binding(
            get: { store.dataFileStatus.hasUnresolvedReadFailure && !store.dataWarningDismissed },
            set: { if !$0 { store.dismissDataReadWarning() } }
        )
    }

    private var readErrorAlertMessage: String {
        if store.dataFileStatus == .backupFailed {
            return "原有名片数据无法读取，备份也未成功。为避免丢失唯一的数据文件，当前已禁止写入。"
        }
        return "原有名片数据无法读取，已成功备份原始文件。应用无法自动恢复这些名片。你可以暂不处理，或在保留备份的前提下开始一个新的名片库。"
    }

    private var operationErrorBinding: Binding<Bool> {
        Binding(
            get: { operationError != nil },
            set: { if !$0 { operationError = nil } }
        )
    }
}

#Preview("空名片夹") {
    CardListView(store: CardStore())
}

#Preview("含模拟数据") {
    let store = CardStore()
    store.loadSampleData()
    return CardListView(store: store)
}
