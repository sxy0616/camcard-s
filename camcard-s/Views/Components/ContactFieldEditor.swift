import SwiftUI
import UIKit

/// 编辑页中的单行文本字段：左侧图标 + 标题，右侧输入框。
struct EditorFieldRow: View {
    let title: String
    let systemImage: String
    @Binding var text: String
    var keyboard: UIKeyboardType = .default
    var autocapitalization: TextInputAutocapitalization = .sentences

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: systemImage)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(BrandTheme.blue)
                .frame(width: 22)

            Text(title)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .frame(width: 48, alignment: .leading)

            TextField("未填写", text: $text)
                .font(.subheadline)
                .multilineTextAlignment(.trailing)
                .keyboardType(keyboard)
                .textInputAutocapitalization(autocapitalization)
                .autocorrectionDisabled()
        }
        .padding(.vertical, 10)
    }
}

/// 编辑页中的白底圆角分组。
struct EditorSection<Content: View>: View {
    let title: String
    let content: Content

    init(title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)

            VStack(spacing: 0) {
                content
            }
            .brandCard(padding: 12)
        }
    }
}

/// 多值电话编辑列表：每行可选择类型、编辑号码、删除；底部可新增。
struct PhoneEditorList: View {
    @Binding var phones: [PhoneEntry]

    var body: some View {
        ForEach($phones) { $entry in
            VStack(spacing: 0) {
                HStack(spacing: 10) {
                    Menu {
                        ForEach(PhoneLabel.allCases, id: \.self) { label in
                            Button {
                                entry.label = label
                            } label: {
                                Text(label.displayName)
                            }
                        }
                    } label: {
                        Text(entry.label.displayName)
                            .font(.caption.weight(.medium))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(BrandTheme.blue.opacity(0.1))
                            .foregroundStyle(BrandTheme.blue)
                            .clipShape(Capsule())
                    }

                    TextField("电话号码", text: $entry.number)
                        .font(.subheadline)
                        .keyboardType(.phonePad)

                    Button {
                        phones.removeAll { $0.id == entry.id }
                    } label: {
                        Image(systemName: "minus.circle.fill")
                            .foregroundStyle(.tertiary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("删除该电话")
                }
                .padding(.vertical, 9)

                Divider()
            }
        }

        Button {
            phones.append(PhoneEntry(label: .mobile, number: ""))
        } label: {
            Label("添加电话", systemImage: "plus.circle")
                .font(.subheadline)
        }
        .padding(.top, 10)
    }
}

/// 多值邮箱编辑列表。
struct EmailEditorList: View {
    @Binding var emails: [String]

    var body: some View {
        ForEach(emails.indices, id: \.self) { index in
            VStack(spacing: 0) {
                HStack(spacing: 10) {
                    Text("邮箱")
                        .font(.caption.weight(.medium))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(BrandTheme.blue.opacity(0.1))
                        .foregroundStyle(BrandTheme.blue)
                        .clipShape(Capsule())

                    TextField("name@example.com", text: $emails[index])
                        .font(.subheadline)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()

                    Button {
                        guard emails.indices.contains(index) else { return }
                        emails.remove(at: index)
                    } label: {
                        Image(systemName: "minus.circle.fill")
                            .foregroundStyle(.tertiary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("删除该邮箱")
                }
                .padding(.vertical, 9)

                Divider()
            }
        }

        Button {
            emails.append("")
        } label: {
            Label("添加邮箱", systemImage: "plus.circle")
                .font(.subheadline)
        }
        .padding(.top, 10)
    }
}
