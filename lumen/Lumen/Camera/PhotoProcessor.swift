import Foundation
import AVFoundation

final class PhotoProcessor: NSObject, AVCapturePhotoCaptureDelegate {

    private let done: (Data?, Error?) -> Void

    init(done: @escaping (Data?, Error?) -> Void) {
        self.done = done
    }

    func photoOutput(_ output: AVCapturePhotoOutput,
                     didFinishProcessingPhoto photo: AVCapturePhoto,
                     error: Error?) {
        if let error = error {
            done(nil, error)
            return
        }
        guard let data = photo.fileDataRepresentation() else {
            done(nil, NSError(domain: "lumen.photo", code: -1,
                              userInfo: [NSLocalizedDescriptionKey: "没有拿到照片数据"]))
            return
        }
        done(data, nil)
    }
}
