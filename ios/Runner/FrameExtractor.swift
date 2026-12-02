import Foundation
import AVFoundation
import UIKit
import Flutter

/// 视频抽帧（决策 D1：甲-1 原生 AVAssetImageGenerator，禁 ffmpeg / video_thumbnail）。
/// 通道名与 Dart 侧 VideoFrameExtractor 对应：daily_speak/frame_extractor。
/// 抽帧产物写系统临时目录，分析后由 Dart 调 deleteFrames 删除（决策 D3）。
class FrameExtractor {
    static let channelName = "daily_speak/frame_extractor"

    static func register(with registrar: FlutterPluginRegistrar) {
        let channel = FlutterMethodChannel(name: channelName, binaryMessenger: registrar.messenger())
        channel.setMethodCallHandler { call, result in
            switch call.method {
            case "extractFrames":
                guard let args = call.arguments as? [String: Any],
                      let videoPath = args["path"] as? String else {
                    result(FlutterError(code: "BAD_ARGS", message: "path required", details: nil))
                    return
                }
                let intervalMs = (args["intervalMs"] as? Int) ?? 200
                result(FrameExtractor.extractFrames(videoPath: videoPath, intervalMs: intervalMs))
            case "deleteFrames":
                guard let args = call.arguments as? [String: Any],
                      let paths = args["paths"] as? [String] else {
                    result(0)
                    return
                }
                var deleted = 0
                for p in paths where FileManager.default.fileExists(atPath: p) {
                    try? FileManager.default.removeItem(atPath: p)
                    deleted += 1
                }
                result(deleted)
            default:
                result(FlutterMethodNotImplemented)
            }
        }
    }

    private static func extractFrames(videoPath: String, intervalMs: Int) -> [String] {
        let asset = AVURLAsset(url: URL(fileURLWithPath: videoPath))
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = .zero
        let duration = CMTimeGetSeconds(asset.duration)
        guard duration > 0 else { return [] }
        var paths: [String] = []
        let tmp = FileManager.default.temporaryDirectory
        var t = 0.0
        var index = 0
        while t <= duration {
            let cmt = CMTime(seconds: t, preferredTimescale: 600)
            if let cg = try? generator.copyCGImage(at: cmt, actualTime: nil) {
                let img = UIImage(cgImage: cg)
                // 长边缩到 640px（文档 4.5 甲-1）
                let longSide = max(img.size.width, img.size.height)
                var finalImage = img
                if longSide > 640 {
                    let scale = 640.0 / longSide
                    let size = CGSize(width: img.size.width * scale, height: img.size.height * scale)
                    UIGraphicsBeginImageContextWithOptions(size, false, 1.0)
                    img.draw(in: CGRect(origin: .zero, size: size))
                    finalImage = UIGraphicsGetImageFromCurrentImageContext() ?? img
                    UIGraphicsEndImageContext()
                }
                if let data = finalImage.jpegData(compressionQuality: 0.85) {
                    let f = tmp.appendingPathComponent("pose_f\(index).jpg")
                    try? data.write(to: f)
                    paths.append(f.path)
                    index += 1
                }
            }
            t += Double(intervalMs) / 1000.0
        }
        return paths
    }
}
