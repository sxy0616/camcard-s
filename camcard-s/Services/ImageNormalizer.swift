import UIKit

/// 图片方向归一化工具（对应课程要求 7.3 中的“方向校正”）。
///
/// 拍摄或从相册导入的图片常带有 EXIF 方向（`UIImage.Orientation` 非 `.up`），
/// 其像素方向与用户看到的显示方向不一致。若不先归一化，会出现两个问题：
/// 1. 边界检测在原始像素上运行，而叠画/显示按显示方向呈现，导致坐标错位；
/// 2. 透视校正输出的图片方向与预期不符（竖版被拍成横版等）。
///
/// 本工具把图片“烧制”为正立像素（`orientation == .up`），使后续的
/// 显示、边界检测、透视校正与 OCR 全部基于同一套正立像素坐标。
enum ImageNormalizer {

    /// 将任意方向的 `UIImage` 归一化为正立（`.up`）图像。
    ///
    /// - 已是 `.up` 的图片原样返回（无额外绘制开销）。
    /// - 其余方向通过 `draw(in:)` 应用方向变换，得到正立像素。
    static func upright(_ image: UIImage) -> UIImage {
        guard image.imageOrientation != .up else { return image }
        guard image.size.width > 0, image.size.height > 0 else { return image }

        let format = UIGraphicsImageRendererFormat()
        format.scale = image.scale
        format.opaque = false
        let renderer = UIGraphicsImageRenderer(size: image.size, format: format)
        return renderer.image { _ in
            // CGRect 使用图片的显示尺寸；draw(in:) 会按 imageOrientation 完成旋转/镜像。
            image.draw(in: CGRect(origin: .zero, size: image.size))
        }
    }
}
