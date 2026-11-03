import Foundation
import UIKit

/// 名片图片的本地文件存取。
///
/// 扫描得到的原始图片写入应用支持目录（Application Support），返回可持久保存的本地路径，
/// 供 `BusinessCard.originalImagePath` 使用。本类型只负责图片文件 I/O，不涉及名片数据层。
enum CardImageStore {

    /// 图片子目录名。
    private static let directoryName = "card-images"

    /// 将图片以 JPEG 写入应用支持目录，返回其本地路径；失败返回 `nil`。
    static func save(_ image: UIImage, id: UUID = UUID()) -> String? {
        guard let data = image.jpegData(compressionQuality: 0.9) else { return nil }

        let fileManager = FileManager.default
        guard let baseURL = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            return nil
        }

        let directory = baseURL.appendingPathComponent(directoryName, isDirectory: true)
        let fileURL = directory.appendingPathComponent("\(id.uuidString).jpg")

        do {
            try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
            try data.write(to: fileURL, options: .atomic)
            return fileURL.path
        } catch {
            return nil
        }
    }

    /// 由本地路径读取图片；路径无效或文件不存在返回 `nil`。
    static func load(from path: String?) -> UIImage? {
        guard let path, !path.isEmpty else { return nil }
        return UIImage(contentsOfFile: path)
    }
}
