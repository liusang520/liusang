import SwiftUI
import AVFoundation

final class PreviewContainerView: UIView {
    override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
    var previewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }

    override func layoutSubviews() {
        super.layoutSubviews()
        // 预览层跟着界面方向走（iPad 横屏也对），不做任何滤镜
        if let conn = previewLayer.connection, conn.isVideoOrientationSupported {
            let want = DeviceProfile.videoOrientation
            if conn.videoOrientation != want { conn.videoOrientation = want }
        }
        previewLayer.frame = bounds
    }
}

struct CameraPreview: UIViewRepresentable {
    let session: AVCaptureSession
    let proxy: PreviewProxy

    func makeUIView(context: Context) -> PreviewContainerView {
        let v = PreviewContainerView()
        v.backgroundColor = .black
        v.previewLayer.session = session
        v.previewLayer.videoGravity = .resizeAspectFill
        proxy.layer = v.previewLayer
        return v
    }

    func updateUIView(_ uiView: PreviewContainerView, context: Context) {
        if uiView.previewLayer.session !== session {
            uiView.previewLayer.session = session
        }
        proxy.layer = uiView.previewLayer
    }
}
