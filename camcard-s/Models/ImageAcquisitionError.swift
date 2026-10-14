import Foundation

/// 获取名片图片失败的原因（相机拍摄或照片导入）。
///
/// 与“用户主动取消”严格区分：取消走各视图自身的取消回调，本类型只表示真实的获取失败，
/// 用于让上层给出明确提示并允许重试/重新选择，而不会把取消误报为错误。
enum ImageAcquisitionError: Error {
    /// 来源未提供可读取的图片（例如相机回调缺少原图、所选项目无法解码为图片）。
    case unreadableImage
    /// 读取图片数据失败，携带底层错误。
    case loadFailed(underlying: Error)
}
