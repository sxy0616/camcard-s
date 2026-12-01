import SwiftUI
import UIKit

/// 人工校正 / 手动录入页：仿名片全能王“编辑名片”布局，支持多手机号、多邮箱与电话类型切换。
///
/// 这是 Human-in-the-Loop 环节：OCR → 规则解析 → **用户检查/修改** → 保存。
/// 初始值来自 `BusinessCardFieldParser`；空字段保存时仍为 `nil`，不做任何补全。
struct CardCorrectionView: View {
    let image: UIImage?
    /// OCR 原始文本，用于对照校正 OCR 错字。
    let rawText: String
    /// 用户确认后回传最终字段；抛出错误时停留在本页并提示。
    var onSave: (ContactFields) throws -> Void

    @State private var fields: ContactFields
    @State private var showEmptyConfirmation = false
    @State private var saveErrorMessage: String?

    init(image: UIImage?, rawText: String, onSave: @escaping (ContactFields) throws -> Void) {
        self.image = image
        self.rawText = rawText
        self.onSave = onSave
        _fields = State(initialValue: BusinessCardFieldParser().parse(rawText))
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                if let image {
                    imageHeader(image)
                }

                EditorSection(title: "基本信息") {
                    EditorFieldRow(title: "姓名", systemImage: "person", text: binding(\.name))
                    Divider()
                    EditorFieldRow(title: "公司", systemImage: "building.2", text: binding(\.company))
                    Divider()
                    EditorFieldRow(title: "职位", systemImage: "briefcase", text: binding(\.jobTitle))
                }

                EditorSection(title: "联系方式") {
                    PhoneEditorList(phones: $fields.phones)
                    Divider()
                    EmailEditorList(emails: $fields.emails)
                    Divider()
                    EditorFieldRow(
                        title: "网站",
                        systemImage: "globe",
                        text: binding(\.website),
                        keyboard: .URL,
                        autocapitalization: .never
                    )
                    Divider()
                    EditorFieldRow(title: "地址", systemImage: "mappin.and.ellipse", text: binding(\.address))
                }

                if !rawText.isEmpty {
                    rawTextSection
                }
            }
            .padding(16)
        }
        .background(BrandTheme.background)
        .navigationTitle("编辑名片")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("保存") { attemptSave() }
                    .fontWeight(.semibold)
            }
        }
        .confirmationDialog(
            "还没有填写任何内容",
            isPresented: $showEmptyConfirmation,
            titleVisibility: .visible
        ) {
            Button("仍然保存") { performSave() }
            Button("返回填写", role: .cancel) {}
        } message: {
            Text("保存后这张名片会被标记为“待补录”，可稍后补全。")
        }
        .alert(
            "保存失败",
            isPresented: Binding(
                get: { saveErrorMessage != nil },
                set: { if !$0 { saveErrorMessage = nil } }
            )
        ) {
            Button("好", role: .cancel) { saveErrorMessage = nil }
        } message: {
            Text(saveErrorMessage ?? "")
        }
    }

    // MARK: - 子视图

    private func imageHeader(_ image: UIImage) -> some View {
        Image(uiImage: image)
            .resizable()
            .scaledToFit()
            .frame(maxHeight: 190)
            .frame(maxWidth: .infinity)
            .background(Color.white)
            .clipShape(RoundedRectangle(cornerRadius: BrandTheme.cornerRadius, style: .continuous))
            .shadow(color: .black.opacity(0.08), radius: 12, y: 6)
    }

    private var rawTextSection: some View {
        DisclosureGroup {
            Text(rawText)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 8)
                .textSelection(.enabled)
        } label: {
            Label("OCR 原文（对照校正）", systemImage: "doc.text.magnifyingglass")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .brandCard()
    }

    // MARK: - 绑定与保存

    private func binding(_ keyPath: WritableKeyPath<ContactFields, String?>) -> Binding<String> {
        Binding(
            get: { fields[keyPath: keyPath] ?? "" },
            set: { fields[keyPath: keyPath] = Self.trimmedOrNil($0) }
        )
    }

    /// 空表单先确认，避免用户误存一张全空白名片。
    private func attemptSave() {
        if sanitizedFields.hasAnyValue {
            performSave()
        } else {
            showEmptyConfirmation = true
        }
    }

    private func performSave() {
        do {
            try onSave(sanitizedFields)
        } catch {
            saveErrorMessage = error.localizedDescription
        }
    }

    /// 去掉空行，避免把用户点开又没填的编辑行写进数据。
    private var sanitizedFields: ContactFields {
        var result = fields
        result.phones = result.phones.filter {
            !$0.number.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        result.emails = result.emails.filter {
            !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        return result
    }

    private static func trimmedOrNil(_ text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}

#Preview {
    NavigationStack {
        CardCorrectionView(
            image: nil,
            rawText: "王小明 BB\nCompany: 上海智联科技有限公司\nTitle: 研发总监\nMobile: +86 138-0000-0001\nTel: +86 21-6666-8888\nEmail: wangxm@zhillian.example.cn\nWeb:www.zhilian.example.cn\nAddr: 上海市浦东新区张江高科技园区博云路 2 号",
            onSave: { _ in }
        )
    }
}
