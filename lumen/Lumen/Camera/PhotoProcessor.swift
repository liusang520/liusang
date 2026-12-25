import Foundation
import AVFoundation

/// 一次拍摄的产物：静态照片文件 + （实况时）配对视频文件
struct CaptureResult {
    let photoFile: URL
    let movieFile: URL?
    var isLive: Bool { movieFile != nil }
}

final class PhotoProcessor: NSObject, AVCapturePhotoCaptureDelegate {

    private let done: (CaptureResult?, Error?) -> Void

    private var photoFile: URL?
    private var movieFile: URL?
    private var failure: Error?
    private var finished = false

    init(done: @escaping (CaptureResult?, Error?) -> Void) {
        self.done = done
    }

    /// 按文件头判断真实类型：ftyp 开头是 HEIC，FFD8 开头是 JPEG
    /// （扩展名和真实数据对不上时，相册写入会出问题）
    static func ext(for data: Data) -> String {
        let head = [UInt8](data.prefix(12))
        if head.count >= 8,
           head[4] == 0x66, head[5] == 0x74, head[6] == 0x79, head[7] == 0x70 {
            return "heic"
        }
        return "jpg"
    }

    private func fail(_ e: Error) {
        if failure == nil { failure = e }
    }

    // 静态帧
    func photoOutput(_ output: AVCapturePhotoOutput,
                     didFinishProcessingPhoto photo: AVCapturePhoto,
                     error: Error?) {
        if let error = error {
            fail(error)
            return
        }
        guard let data = photo.fileDataRepresentation() else {
            fail(NSError(domain: "lumen.photo", code: -1,
                         userInfo: [NSLocalizedDescriptionKey: "没有拿到照片数据"]))
            return
        }
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("lumen_\(UUID().uuidString).\(PhotoProcessor.ext(for: data))")
        do {
            try data.write(to: url)
            photoFile = url
        } catch {
            fail(error)
        }
    }

    // 实况附带的动态片段（系统写入我们给的临时路径）
    func photoOutput(_ output: AVCapturePhotoOutput,
                     didFinishProcessingLivePhotoToMovieFileAt outputFileURL: URL,
                     duration: CMTime,
                     photoDisplayTime: CMTime,
                     resolvedSettings: AVCaptureResolvedPhotoSettings,
                     error: Error?) {
        if let error = error {
            fail(error)
            return
        }
        movieFile = outputFileURL
    }

    // 整次拍摄收尾（此时静态帧与动态片段都已完成）
    func photoOutput(_ output: AVCapturePhotoOutput,
                     didFinishCaptureFor resolvedSettings: AVCaptureResolvedPhotoSettings,
                     error: Error?) {
        guard !finished else { return }
        finished = true
        if let e = error {
            cleanup()
            done(nil, e)
            return
        }
        if let f = failure {
            cleanup()
            done(nil, f)
            return
        }
        guard let pf = photoFile else {
            done(nil, NSError(domain: "lumen.photo", code: -2,
                              userInfo: [NSLocalizedDescriptionKey: "照片没写出来"]))
            return
        }
        // 实况请求了但片段没落地 → 退回普通照片，不丢这张
        done(CaptureResult(photoFile: pf, movieFile: movieFile), nil)
    }

    private func cleanup() {
        if let p = photoFile { try? FileManager.default.removeItem(at: p) }
        if let m = movieFile { try? FileManager.default.removeItem(at: m) }
        photoFile = nil
        movieFile = nil
    }
}
