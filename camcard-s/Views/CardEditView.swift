import SwiftUI
import UIKit

/// 名片编辑页：修改已有名片的联系人字段、备注与多值联系方式。
///
/// 与新建时的 `CardCorrectionView` 不同，这里基于已保存的 `BusinessCard` 编辑，
/// 保留 id / 图片路径 / OCR 原始文本 / 标签 / 创建时间不变。
struct CardEditView: View {
    let card: BusinessCard
    let store: CardStore

    @Environment(\.dismiss) private var dismiss

    @State private var fields: ContactFields
    @State private var notes: String
    @State private var saveErrorMessage: String?

    init(card: BusinessCard, store: CardStore) {
        self.card = card
        self.store = store
        _fields = State(initialValue: ContactFields(
            name: card.name,
            company: card.company,
            jobTitle: card.jobTitle,
            website: card.website,
            address: card.address,
            phones: card.phones,
            emails: card.emails
        ))
        _notes = State(initialValue: card.notes ?? "")
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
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

                EditorSection(title: "备注") {
                    TextField("添加备注", text: $notes, axis: .vertical)
                        .font(.subheadline)
                        .lineLimit(3...6)
                        .padding(.vertical, 8)
                }
            }
            .padding(16)
        }
        .background(BrandTheme.background)
        .navigationTitle("编辑名片")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("保存", action: save)
                    .fontWeight(.semibold)
            }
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

    // MARK: - 逻辑

    private func save() {
        var updated = card
        updated.name = fields.name
        updated.company = fields.company
        updated.jobTitle = fields.jobTitle
        updated.website = fields.website
        updated.address = fields.address
        updated.phones = fields.phones.filter {
            !$0.number.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        updated.emails = fields.emails.filter {
            !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        updated.notes = Self.trimmedOrNil(notes)
        // 编辑并保存即视为用户已人工校正过字段；若被清空则回到“待补录”。
        updated.recognitionStatus = fields.hasAnyValue ? .recognized : .pending

        do {
            try store.update(updated)
            dismiss()
        } catch {
            saveErrorMessage = error.localizedDescription
        }
    }

    // MARK: - 绑定

    private func binding(_ keyPath: WritableKeyPath<ContactFields, String?>) -> Binding<String> {
        Binding(
            get: { fields[keyPath: keyPath] ?? "" },
            set: { fields[keyPath: keyPath] = Self.trimmedOrNil($0) }
        )
    }

    private static func trimmedOrNil(_ text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}

#Preview {
    NavigationStack {
        CardEditView(card: PreviewSamples.cards[0], store: CardStore())
    }
}
