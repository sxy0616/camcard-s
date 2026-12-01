import Contacts
import Foundation

/// 写入系统通讯录的结果。
enum ContactWriteResult: Equatable {
    case saved
    /// 用户拒绝或系统限制了通讯录权限。
    case denied
    case failed(String)
}

/// 把 `BusinessCard` 写入系统通讯录（Contacts 框架）。
///
/// 相比分享文本，写入通讯录能保留多号码、多邮箱与传真类型，是“导出为联系人”的原生路径。
enum ContactWriter {

    /// 请求权限并创建一条新联系人。
    ///
    /// 不做同名合并：每次导出都新增一条，避免误改用户已有联系人。
    @MainActor
    static func save(_ card: BusinessCard) async -> ContactWriteResult {
        let store = CNContactStore()
        let authorized = await ensureAccess(store)
        guard authorized else { return .denied }

        let contact = CNMutableContact()
        contact.givenName = card.name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        contact.organizationName = card.company?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        contact.jobTitle = card.jobTitle?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

        contact.phoneNumbers = card.phones.compactMap { entry in
            let number = entry.number.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !number.isEmpty else { return nil }
            return CNLabeledValue(label: cnLabel(for: entry.label), value: CNPhoneNumber(stringValue: number))
        }

        contact.emailAddresses = card.emails.compactMap { email in
            let value = email.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !value.isEmpty else { return nil }
            return CNLabeledValue(label: CNLabelWork, value: value as NSString)
        }

        if let website = card.website?.trimmingCharacters(in: .whitespacesAndNewlines), !website.isEmpty {
            contact.urlAddresses = [CNLabeledValue(label: CNLabelURLAddressHomePage, value: website as NSString)]
        }

        if let address = card.address?.trimmingCharacters(in: .whitespacesAndNewlines), !address.isEmpty {
            let postal = CNMutablePostalAddress()
            postal.street = address
            contact.postalAddresses = [CNLabeledValue(label: CNLabelWork, value: postal)]
        }

        let request = CNSaveRequest()
        request.add(contact, toContainerWithIdentifier: nil)
        do {
            try store.execute(request)
            return .saved
        } catch {
            return .failed(error.localizedDescription)
        }
    }

    private static func ensureAccess(_ store: CNContactStore) async -> Bool {
        switch CNContactStore.authorizationStatus(for: .contacts) {
        case .authorized, .limited:
            return true
        case .denied, .restricted:
            return false
        case .notDetermined:
            return await withCheckedContinuation { continuation in
                store.requestAccess(for: .contacts) { granted, _ in
                    continuation.resume(returning: granted)
                }
            }
        @unknown default:
            return false
        }
    }

    private static func cnLabel(for label: PhoneLabel) -> String {
        switch label {
        case .mobile: return CNLabelPhoneNumberMobile
        case .work: return CNLabelWork
        case .fax: return CNLabelPhoneNumberWorkFax
        case .other: return CNLabelPhoneNumberMain
        }
    }
}
