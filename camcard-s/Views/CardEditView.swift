import SwiftUI
import UIKit

/// 名片编辑页：修改已有名片的联系人字段与备注。
///
/// 与新建时的 `CardCorrectionView` 不同，这里基于已保存的 `BusinessCard` 编辑，
/// 保留 id / 图片路径 / OCR 原始文本 / 标签 / 创建时间不变。
struct CardEditView: View {
    let card: BusinessCard
    let store: CardStore

    @Environment(\.dismiss) private var dismiss

    @State private var fields: ContactFields
    @State private var notes: String

    init(card: BusinessCard, store: CardStore) {
        self.card = card
        self.store = store
        _fields = State(initialValue: ContactFields(
            name: card.name,
            company: card.company,
            jobTitle: card.jobTitle,
            mobile: card.mobile,
            phone: card.phone,
            email: card.email,
            website: card.website,
            address: card.address
        ))
        _notes = State(initialValue: card.notes ?? "")
    }

    var body: some View {
        Form {
            Section("基本信息") {
                fieldRow("姓名", systemImage: "person", binding: binding(\.name))
                fieldRow("公司", systemImage: "building.2", binding: binding(\.company))
                fieldRow("职位", systemImage: "briefcase", binding: binding(\.jobTitle))
            }

            Section("联系方式") {
                fieldRow("手机", systemImage: "iphone", binding: binding(\.mobile), keyboard: .phonePad)
                fieldRow("电话", systemImage: "phone", binding: binding(\.phone), keyboard: .phonePad)
                fieldRow("邮箱", systemImage: "envelope", binding: binding(\.email), keyboard: .emailAddress, autocapitalization: .never)
                fieldRow("网站", systemImage: "globe", binding: binding(\.website), keyboard: .URL, autocapitalization: .never)
                fieldRow("地址", systemImage: "mappin.and.ellipse", binding: binding(\.address))
            }

            Section("备注") {
                TextField("添加备注", text: $notes, axis: .vertical)
                    .lineLimit(3...6)
            }
        }
        .navigationTitle("编辑名片")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("保存", action: save)
            }
        }
    }

    // MARK: - 逻辑

    private func save() {
        var updated = card
        updated.name = fields.name
        updated.company = fields.company
        updated.jobTitle = fields.jobTitle
        updated.mobile = fields.mobile
        updated.phone = fields.phone
        updated.email = fields.email
        updated.website = fields.website
        updated.address = fields.address
        updated.notes = Self.trimmedOrNil(notes)
        // 编辑并保存即视为用户已人工校正过字段，标记为已识别。
        updated.recognitionStatus = .recognized
        store.update(updated)
        dismiss()
    }

    // MARK: - 子视图与绑定

    private func fieldRow(
        _ title: String,
        systemImage: String,
        binding: Binding<String>,
        keyboard: UIKeyboardType = .default,
        autocapitalization: TextInputAutocapitalization = .sentences
    ) -> some View {
        HStack {
            Label(title, systemImage: systemImage)
                .foregroundStyle(.secondary)
            TextField("未填写", text: binding)
                .multilineTextAlignment(.trailing)
                .keyboardType(keyboard)
                .textInputAutocapitalization(autocapitalization)
        }
    }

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