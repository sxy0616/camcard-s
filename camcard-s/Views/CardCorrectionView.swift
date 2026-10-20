import SwiftUI
import UIKit

/// 人工校正页：对 AI 解析出的字段进行确认与修改，确认后保存。
///
/// 这是 Human-in-the-Loop 环节：OCR → 规则解析 → **用户检查/修改** → 保存。
/// 初始值来自 `BusinessCardFieldParser` 的解析结果，用户可逐字段修改。
/// 空字段显示“未填写”，保存时仍为 `nil`，不做任何补全。
struct CardCorrectionView: View {
    let image: UIImage?
    /// OCR 原始文本，用于对照校正 OCR 错字。
    let rawText: String
    /// 用户确认后回传最终字段。
    var onSave: (ContactFields) -> Void

    @State private var fields: ContactFields

    init(image: UIImage?, rawText: String, onSave: @escaping (ContactFields) -> Void) {
        self.image = image
        self.rawText = rawText
        self.onSave = onSave
        _fields = State(initialValue: BusinessCardFieldParser().parse(rawText))
    }

    var body: some View {
        Form {
            if let image {
                Section {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .frame(maxHeight: 160)
                        .frame(maxWidth: .infinity)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                }
                .listRowInsets(EdgeInsets())
            }

            if !rawText.isEmpty {
                Section {
                    DisclosureGroup("OCR 原文（对照校正）") {
                        Text(rawText)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }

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
        }
        .navigationTitle("确认名片信息")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("保存", action: { onSave(fields) })
            }
        }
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

    /// 将可选字段包装为文本输入绑定：空串显示占位，保存时空串归一为 `nil`。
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
        CardCorrectionView(
            image: nil,
            rawText: "朱宏明\nProfessor\nTongji University\nMobile: 13800001234",
            onSave: { _ in }
        )
    }
}