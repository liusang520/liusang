import Foundation
import AVFoundation
import UIKit
import Photos

/// 只用来把 SwiftUI 视图里点到的位置换算成摄像头坐标，不做任何预览处理。
final class PreviewProxy {
    weak var layer: AVCaptureVideoPreviewLayer?
}

final class CameraEngine: NSObject, ObservableObject {

    let session = AVCaptureSession()
    let proxy = PreviewProxy()

    // 状态
    @Published var ready = false
    @Published var denied = false
    @Published var chips: [Double] = [1.0]
    @Published var chipActive: Double = 1.0
    @Published var zoom: CGFloat = 1.0
    @Published var isFront = false
    @Published var recording = false
    @Published var recSeconds: Double = 0
    @Published var lastPhoto: UIImage?
    @Published var shotCount = 0
    @Published var burstFiring = false
    @Published var toast: String = ""
    @Published var manual = false
    @Published var focusLocked = false
    @Published var iso: Float = 100
    @Published var shutterIdx = 5
    @Published var ev: Float = 0
    @Published var wb: Float = 5200
    @Published var lensPos: Float = 0.6
    @Published var isoMin: Float = 24
    @Published var isoMax: Float = 3000
    @Published var torchOn = false
    @Published var busy = false
    @Published var liveOn = false
    @Published var liveSupported = false
    @Published var lastWasLive = false
    @Published var aeafLocked = false
    // 机型能力：iPad Pro 2017 这一类没有闪光灯、没有超广角，但有 4K
    @Published var hasFlash = false
    @Published var hasTorch = false
    @Published var supports4K = false
    @Published var video4K = false
    @Published var sharpen = false

    // 由界面同步下来的设置
    var flash: FlashSetting = .off
    var quality: QualityMode = .fast
    var mirrorFront = true

    // 快门档位（分母）
    let shutterStops: [Int] = [8000, 4000, 2000, 1000, 500, 250, 125, 60, 30, 15, 8, 4, 2, 1]

    private let queue = DispatchQueue(label: "lumen.session", qos: .userInitiated)
    private let photoOut = AVCapturePhotoOutput()
    private let movieOut = AVCaptureMovieFileOutput()
    private var videoInput: AVCaptureDeviceInput?
    private var audioInput: AVCaptureDeviceInput?
    private var device: AVCaptureDevice?
    private var position: AVCaptureDevice.Position = .back
    private var inflight: [PhotoProcessor] = []
    private var recTimer: Timer?
    private var toastTimer: Timer?
    private var burstTimer: Timer?
    private var burstN = 0
    private var starting = false

    // MARK: - 生命周期

    func start() {
        if denied || ready || starting { return }
        starting = true
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            configure(position: .back, chip: 1.0)
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] ok in
                guard let self = self else { return }
                if ok {
                    self.configure(position: .back, chip: 1.0)
                } else {
                    DispatchQueue.main.async {
                        self.denied = true
                        self.starting = false
                    }
                }
            }
        default:
            denied = true
            starting = false
        }
    }

    func stop() {
        stopBurst()
        if movieOut.isRecording { movieOut.stopRecording() }
        queue.async { [weak self] in
            guard let self = self else { return }
            if self.session.isRunning { self.session.stopRunning() }
        }
    }

    func recheckPermission() {
        denied = false
        starting = false
        start()
    }

    // MARK: - 会话配置

    private func configure(position: AVCaptureDevice.Position, chip: Double) {
        queue.async { [weak self] in
            guard let self = self else { return }
            self.session.beginConfiguration()
            self.session.sessionPreset = .photo

            for i in self.session.inputs { self.session.removeInput(i) }
            for o in self.session.outputs { self.session.removeOutput(o) }
            self.videoInput = nil
            self.audioInput = nil

            if self.session.canAddOutput(self.photoOut) {
                self.session.addOutput(self.photoOut)
            }
            // 允许最高的质量等级，但每张照片自己声明要不要 — 默认只要速度
            self.photoOut.maxPhotoQualityPrioritization = .quality
            // 录像输出只在录像模式挂上：它和实况抢同一套资源，常驻会让部分机型判定「不支持实况」
            if self.session.outputs.contains(self.movieOut) {
                self.session.removeOutput(self.movieOut)
            }

            let wantLens: LensKind = (position == .back && chip < 0.75) ? .ultraWide : .wide
            guard let dev = CameraEngine.pickDevice(position: position, lens: wantLens),
                  let input = try? AVCaptureDeviceInput(device: dev) else {
                self.session.commitConfiguration()
                DispatchQueue.main.async {
                    self.starting = false
                    self.show("找不到可用的摄像头")
                }
                return
            }
            if self.session.canAddInput(input) {
                self.session.addInput(input)
            }
            self.videoInput = input
            self.device = dev
            self.position = position
            self.tune(dev)
            // 实况必须在 input 已经挂上之后判断，否则某些机型会误报不支持
            self.photoOut.isLivePhotoCaptureEnabled = self.photoOut.isLivePhotoCaptureSupported
            Crumbs.mark("configure.done")
            let flash = dev.hasFlash
            let torch = dev.hasTorch
            let uhd = CameraEngine.canShoot4K(dev)

            self.session.commitConfiguration()

            // commit 之后再校准一次：有些机型要到 input/输出都挂稳了才认「支持实况」
            if self.photoOut.isLivePhotoCaptureSupported && !self.photoOut.isLivePhotoCaptureEnabled {
                self.session.beginConfiguration()
                self.photoOut.isLivePhotoCaptureEnabled = true
                self.session.commitConfiguration()
            }

            if !self.session.isRunning {
                self.session.startRunning()
            }

            let ultra = CameraEngine.hasUltraWide()
            DispatchQueue.main.async {
                self.starting = false
                self.ready = true
                self.denied = false
                self.isFront = (position == .front)
                self.chips = position == .front ? [1.0, 2.0] : (ultra ? [0.5, 1.0, 2.0] : [1.0, 2.0])
                self.chipActive = chip
                self.liveSupported = self.photoOut.isLivePhotoCaptureSupported
                if !self.liveSupported { self.liveOn = false }
                self.hasFlash = flash
                self.hasTorch = torch
                self.supports4K = uhd
                self.isoMin = dev.activeFormat.minISO
                self.isoMax = min(dev.activeFormat.maxISO, 3200)
                self.iso = max(self.isoMin, min(self.iso, self.isoMax))
                self.applyZoom(chip)
                self.applyManual()
            }
        }
    }

    private static func hasUltraWide() -> Bool {
        let d = AVCaptureDevice.DiscoverySession(deviceTypes: [.builtInUltraWideCamera],
                                                 mediaType: .video,
                                                 position: .back)
        return !d.devices.isEmpty
    }

    /// 这台机器的格式里有没有 4K/30 以上
    private static func canShoot4K(_ d: AVCaptureDevice) -> Bool {
        for f in d.formats {
            let dim = CMVideoFormatDescriptionGetDimensions(f.formatDescription)
            guard dim.width >= 3840, dim.height >= 2160 else { continue }
            for r in f.videoSupportedFrameRateRanges where r.maxFrameRate >= 29.9 {
                return true
            }
        }
        return false
    }

    private static func pickDevice(position: AVCaptureDevice.Position, lens: LensKind) -> AVCaptureDevice? {
        var types: [AVCaptureDevice.DeviceType] = []
        if position == .front {
            types = [.builtInTrueDepthCamera, .builtInWideAngleCamera]
        } else {
            types = (lens == .ultraWide) ? [.builtInUltraWideCamera] : [.builtInWideAngleCamera]
        }
        let session = AVCaptureDevice.DiscoverySession(deviceTypes: types,
                                                       mediaType: .video,
                                                       position: position)
        if let d = session.devices.first { return d }
        // 兜底：找不到就退回普通广角
        let fallback = AVCaptureDevice.DiscoverySession(deviceTypes: [.builtInWideAngleCamera],
                                                        mediaType: .video,
                                                        position: position)
        return fallback.devices.first
    }

    /// 摄像头的固定设置：连续的自动对焦/曝光/白平衡，不需要逐帧干预
    private func tune(_ d: AVCaptureDevice) {
        try? d.lockForConfiguration()
        // 支持 P3 就开到 P3，颜色不灰不塌
        if d.activeFormat.supportedColorSpaces.contains(.P3_D65) {
            d.activeColorSpace = .P3_D65
        }
        if d.isSmoothAutoFocusSupported { d.isSmoothAutoFocusEnabled = true }
        if d.isFocusModeSupported(.continuousAutoFocus) { d.focusMode = .continuousAutoFocus }
        if d.isExposureModeSupported(.continuousAutoExposure) { d.exposureMode = .continuousAutoExposure }
        if d.isWhiteBalanceModeSupported(.continuousAutoWhiteBalance) { d.whiteBalanceMode = .continuousAutoWhiteBalance }
        d.unlockForConfiguration()
    }

    // MARK: - 镜组 / 变焦

    /// 照片走 .photo（画质与速度平衡），录像走 .high（保证 movieOutput 稳定）
    func applyPreset(video: Bool) {
        queue.async { [weak self] in
            guard let self = self else { return }
            if self.movieOut.isRecording { self.movieOut.stopRecording() }
            self.session.beginConfiguration()
            if video {
                // 能上 4K 就上（iPad Pro 2017 的 12MP 主摄支持 4K30）
                if self.session.canAddOutput(self.movieOut),
                   !self.session.outputs.contains(self.movieOut) {
                    self.session.addOutput(self.movieOut)
                }
                self.photoOut.isLivePhotoCaptureEnabled = false
                let want4K = self.video4K && self.session.canSetSessionPreset(.hd4K3840x2160)
                self.session.sessionPreset = want4K ? .hd4K3840x2160 : .high
            } else {
                if self.session.outputs.contains(self.movieOut) {
                    self.session.removeOutput(self.movieOut)
                }
                self.session.sessionPreset = .photo
                self.photoOut.isLivePhotoCaptureEnabled = self.photoOut.isLivePhotoCaptureSupported
            }
            self.session.commitConfiguration()

            if !video,
               self.photoOut.isLivePhotoCaptureSupported,
               !self.photoOut.isLivePhotoCaptureEnabled {
                self.session.beginConfiguration()
                self.photoOut.isLivePhotoCaptureEnabled = true
                self.session.commitConfiguration()
            }

            let live = self.photoOut.isLivePhotoCaptureSupported
            DispatchQueue.main.async {
                self.liveSupported = live
                if !live { self.liveOn = false }
            }
        }
    }

    func selectChip(_ v: Double) {
        guard ready else { return }
        let wantLens: LensKind = (position == .back && v < 0.75) ? .ultraWide : .wide
        let curLens: LensKind = (device?.deviceType == .builtInUltraWideCamera) ? .ultraWide : .wide
        chipActive = v
        if wantLens != curLens && position == .back {
            switchLens(wantLens, chip: v)
        } else {
            applyZoom(v)
        }
    }

    private func switchLens(_ lens: LensKind, chip: Double) {
        queue.async { [weak self] in
            guard let self = self else { return }
            guard let dev = CameraEngine.pickDevice(position: .back, lens: lens),
                  let input = try? AVCaptureDeviceInput(device: dev) else { return }
            self.session.beginConfiguration()
            if let old = self.videoInput { self.session.removeInput(old) }
            if self.session.canAddInput(input) { self.session.addInput(input) }
            self.videoInput = input
            self.device = dev
            self.tune(dev)
            self.session.commitConfiguration()
            DispatchQueue.main.async {
                self.isoMin = dev.activeFormat.minISO
                self.isoMax = min(dev.activeFormat.maxISO, 3200)
                self.applyZoom(chip)
                self.applyManual()
            }
        }
    }

    private func applyZoom(_ chip: Double) {
        guard let d = device else { return }
        let target: CGFloat = (position == .back) ? CGFloat(max(1.0, chip)) : CGFloat(max(1.0, chip))
        let limit = min(d.activeFormat.videoMaxZoomFactor, 8.0)
        try? d.lockForConfiguration()
        d.videoZoomFactor = max(1.0, min(target, limit))
        d.unlockForConfiguration()
        zoom = d.videoZoomFactor
    }

    func setZoom(_ z: CGFloat) {
        guard let d = device else { return }
        let limit = min(d.activeFormat.videoMaxZoomFactor, 8.0)
        let t = max(1.0, min(z, limit))
        try? d.lockForConfiguration()
        d.videoZoomFactor = t
        d.unlockForConfiguration()
        zoom = t
        // 拉过 1.4 倍就把 1x 的角标抬上来
        let nearest = chipForZoom(Double(t))
        if nearest != chipActive && (nearest == 1.0 || nearest == 2.0) {
            chipActive = nearest
        }
    }

    private func chipForZoom(_ z: Double) -> Double {
        if position == .back && z < 0.8 && chips.contains(0.5) { return 0.5 }
        if z >= 1.45 { return 2.0 }
        return 1.0
    }

    func flip() {
        guard ready else { return }
        let target: AVCaptureDevice.Position = (position == .back) ? .front : .back
        configure(position: target, chip: 1.0)
    }

    // MARK: - 对焦 / 测光

    func focus(at p: CGPoint) {
        guard let d = device else { return }
        if aeafLocked {
            unlockAEAF()
            return
        }
        try? d.lockForConfiguration()
        if d.isFocusPointOfInterestSupported {
            d.focusPointOfInterest = p
            if manual {
                d.focusMode = .locked
            } else if d.isFocusModeSupported(.autoFocus) {
                d.focusMode = .autoFocus
            }
        }
        if d.isExposurePointOfInterestSupported && !manual {
            d.exposurePointOfInterest = p
            if d.isExposureModeSupported(.autoExpose) { d.exposureMode = .autoExpose }
        }
        d.unlockForConfiguration()
    }

    // MARK: - 手动参数

    func applyManual() {
        guard let d = device else { return }
        try? d.lockForConfiguration()
        if manual {
            let denom = max(1, shutterStops[max(0, min(shutterStops.count - 1, shutterIdx))])
            let want = CMTime(value: 1, timescale: CMTimeScale(denom))
            let lo = d.activeFormat.minExposureDuration
            let hi = d.activeFormat.maxExposureDuration
            let dur = CMTimeMinimum(CMTimeMaximum(want, lo), hi)
            let isoClamped = max(d.activeFormat.minISO, min(iso, min(d.activeFormat.maxISO, isoMax)))
            d.setExposureModeCustom(duration: dur, iso: isoClamped, completionHandler: nil)

            let tt = AVCaptureDevice.WhiteBalanceTemperatureAndTintValues(temperature: wb, tint: 0)
            var g = d.deviceWhiteBalanceGains(for: tt)
            let cap = d.maxWhiteBalanceGain
            g.redGain = max(1.0, min(g.redGain, cap))
            g.greenGain = max(1.0, min(g.greenGain, cap))
            g.blueGain = max(1.0, min(g.blueGain, cap))
            d.setWhiteBalanceModeLocked(with: g, completionHandler: nil)

            if focusLocked && d.isFocusModeSupported(.locked) {
                d.setFocusModeLocked(lensPosition: max(0.0, min(1.0, lensPos)), completionHandler: nil)
            }
        } else {
            if d.isExposureModeSupported(.continuousAutoExposure) { d.exposureMode = .continuousAutoExposure }
            if d.isWhiteBalanceModeSupported(.continuousAutoWhiteBalance) { d.whiteBalanceMode = .continuousAutoWhiteBalance }
            if d.isFocusModeSupported(.continuousAutoFocus) { d.focusMode = .continuousAutoFocus }
            d.setExposureTargetBias(ev, completionHandler: nil)
        }
        d.unlockForConfiguration()
    }

    func setEV(_ v: Float) {
        ev = v
        guard let d = device, !manual else { return }
        try? d.lockForConfiguration()
        d.setExposureTargetBias(v, completionHandler: nil)
        d.unlockForConfiguration()
    }

    /// 手动面板「重置」
    func resetManual() {
        manual = false
        focusLocked = false
        ev = 0
        iso = max(isoMin, 100)
        shutterIdx = 5
        wb = 5200
        lensPos = 0.6
        applyManual()
    }

    // MARK: - 实况

    func toggleLive() {
        guard liveSupported else {
            show("这台设备的摄像头不支持实况")
            return
        }
        liveOn.toggle()
        Haptics.light()
        show(liveOn ? "实况已开 · 每张带 1.5 秒动态" : "实况已关")
    }

    // MARK: - 锐化

    func toggleSharpen() {
        sharpen.toggle()
        Haptics.light()
        show(sharpen ? "锐化已开：画质模式出片更利（实况不生效）" : "锐化已关")
    }

    // MARK: - 4K

    func toggle4K() {
        guard supports4K else {
            show("这台机器不支持 4K 录像")
            return
        }
        video4K.toggle()
        Haptics.light()
        show(video4K ? "录像切到 4K/30" : "录像切回 1080p/30")
        applyPreset(video: true)
    }

    // MARK: - AE/AF 锁定

    func lockAEAF(at p: CGPoint) {
        guard let d = device else { return }
        try? d.lockForConfiguration()
        if d.isFocusPointOfInterestSupported {
            d.focusPointOfInterest = p
            if d.isFocusModeSupported(.autoFocus) { d.focusMode = .autoFocus }
        }
        if d.isExposurePointOfInterestSupported {
            d.exposurePointOfInterest = p
            if d.isExposureModeSupported(.autoExpose) { d.exposureMode = .autoExpose }
        }
        d.unlockForConfiguration()
        // 先让相机合一次焦，再把对焦与曝光钉死
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { [weak self] in
            guard let self = self, let d2 = self.device else { return }
            try? d2.lockForConfiguration()
            if d2.isFocusModeSupported(.locked) { d2.focusMode = .locked }
            if d2.isExposureModeSupported(.locked) { d2.exposureMode = .locked }
            d2.unlockForConfiguration()
            self.aeafLocked = true
            self.show("AE/AF 已锁定 · 点一下取景框解开")
        }
    }

    func unlockAEAF() {
        guard let d = device else { return }
        try? d.lockForConfiguration()
        if manual {
            d.unlockForConfiguration()
            aeafLocked = false
            applyManual()
            return
        }
        if d.isFocusModeSupported(.continuousAutoFocus) { d.focusMode = .continuousAutoFocus }
        if d.isExposureModeSupported(.continuousAutoExposure) { d.exposureMode = .continuousAutoExposure }
        d.unlockForConfiguration()
        aeafLocked = false
    }

    // MARK: - 手电

    func setTorch(_ on: Bool) {
        guard let d = device, d.hasTorch else { return }
        try? d.lockForConfiguration()
        if on {
            try? d.setTorchModeOn(level: AVCaptureDevice.maxAvailableTorchLevel)
        } else {
            d.torchMode = .off
        }
        d.unlockForConfiguration()
        torchOn = on
    }

    // MARK: - 拍照

    func capture() {
        guard ready, !movieOut.isRecording, session.isRunning else { return }
        guard let videoConn = photoOut.connection(with: .video), videoConn.isEnabled else {
            show("相机还没就绪，稍等一下")
            return
        }
        Crumbs.mark("capture.settings")
        // 用系统默认 settings（编码由系统按当前格式挑），避免指定 HEVC 时格式不匹配抛异常
        let settings = AVCapturePhotoSettings()
        // 不卡的关键：默认只要单帧速度，跳过按帧合成的画质优先路径
        settings.photoQualityPrioritization = quality.prioritization

        // 实况：给这次拍摄一个动态片段的落地路径
        var liveThis = false
        if liveOn && photoOut.isLivePhotoCaptureSupported && photoOut.isLivePhotoCaptureEnabled && !burstFiring {
            let mv = FileManager.default.temporaryDirectory
                .appendingPathComponent("lumen_live_\(UUID().uuidString).mov")
            settings.livePhotoMovieFileURL = mv
            settings.livePhotoVideoCodecType = .hevc
            liveThis = true
        }

        if let d = device, d.hasFlash, !liveThis {
            // 实况和闪光互斥（原生相机同样如此，避免闪光帧与动态片段打架）
            switch flash {
            case .off: settings.flashMode = .off
            case .auto: settings.flashMode = .auto
            case .on: settings.flashMode = .on
            }
        }

        if let conn = photoOut.connection(with: .video) {
            if conn.isVideoOrientationSupported { conn.videoOrientation = DeviceProfile.videoOrientation }
            if conn.isVideoMirroringSupported {
                conn.automaticallyAdjustsVideoMirroring = false
                conn.isVideoMirrored = (position == .front && mirrorFront)
            }
        }

        var holder: PhotoProcessor? = nil
        let proc = PhotoProcessor { [weak self] result, err in
            guard let self = self else { return }
            DispatchQueue.main.async {
                if let h = holder { self.inflight.removeAll { $0 === h } }
            }
            if let result = result {
                self.handleResult(result)
            } else if let err = err {
                self.show("拍失败了：\(err.localizedDescription)")
            }
        }
        holder = proc
        inflight.append(proc)
        Crumbs.mark("capture.fire")
        photoOut.capturePhoto(with: settings, delegate: proc)
    }

    // MARK: - 连拍

    func startBurst() {
        guard ready, !recording, !burstFiring else { return }
        burstFiring = true
        burstN = 0
        capture()
        burstN = 1
        burstTimer = Timer.scheduledTimer(withTimeInterval: 0.30, repeats: true) { [weak self] t in
            guard let self = self else { t.invalidate(); return }
            if self.burstN >= 24 { self.stopBurst(); return }
            self.capture()
            self.burstN += 1
        }
        show("连拍中 · 松手停止")
    }

    func stopBurst() {
        burstTimer?.invalidate()
        burstTimer = nil
        if burstFiring && burstN > 1 { show("连拍 \(burstN) 张") }
        burstFiring = false
    }

    // MARK: - 录像

    func toggleRecording() {
        if movieOut.isRecording {
            movieOut.stopRecording()
            return
        }
        guard ready, !burstFiring else { return }
        guard session.outputs.contains(movieOut) else {
            show("录像还没就绪，再点一下")
            applyPreset(video: true)
            return
        }
        guard let vConn = movieOut.connection(with: .video), vConn.isEnabled else {
            show("录像还没就绪，再点一下")
            return
        }
        ensureAudio()
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("lumen_\(Int(Date().timeIntervalSince1970)).mov")
        if let conn = movieOut.connection(with: .video) {
            if conn.isVideoStabilizationSupported {
                conn.preferredVideoStabilizationMode = .cinematic
            }
            if conn.isVideoOrientationSupported { conn.videoOrientation = DeviceProfile.videoOrientation }
            if conn.isVideoMirroringSupported {
                conn.automaticallyAdjustsVideoMirroring = false
                conn.isVideoMirrored = (position == .front && mirrorFront)
            }
        }
        movieOut.startRecording(to: url, recordingDelegate: self)
        recording = true
        recSeconds = 0
        recTimer = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            self.recSeconds += 0.2
            if self.recSeconds >= 600 { self.toggleRecording() }
        }
    }

    private func ensureAudio() {
        guard audioInput == nil else { return }
        guard AVCaptureDevice.authorizationStatus(for: .audio) != .denied else { return }
        guard let mic = AVCaptureDevice.default(for: .audio),
              let input = try? AVCaptureDeviceInput(device: mic) else { return }
        queue.async { [weak self] in
            guard let self = self else { return }
            self.session.beginConfiguration()
            if self.session.canAddInput(input) {
                self.session.addInput(input)
                self.audioInput = input
            }
            self.session.commitConfiguration()
        }
    }

    // MARK: - 存盘

    /// 落盘：实况走「照片 + 配对视频」同一个创建请求，系统才会认成 Live Photo
    private func handleResult(_ r: CaptureResult) {
        Crumbs.mark("save.start")
        DispatchQueue.main.async { self.busy = true }
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { [weak self] st in
            guard let self = self else { return }
            guard st == .authorized || st == .limited else {
                try? FileManager.default.removeItem(at: r.photoFile)
                if let mv = r.movieFile { try? FileManager.default.removeItem(at: mv) }
                DispatchQueue.main.async {
                    self.busy = false
                    self.show("相册没给权限，照片存不进去")
                }
                return
            }
            let isLive = r.isLive
            // 锐化只动「单张照片」：实况要保住配对元数据，重编码会拆散配对
            let wantSharpen = self.sharpen && !isLive
            var photoURL = r.photoFile
            if wantSharpen, let sharp = PhotoEnhancer.sharpened(from: r.photoFile) {
                photoURL = sharp
            }
            PHPhotoLibrary.shared().performChanges({
                let req = PHAssetCreationRequest.forAsset()
                let opt = PHAssetResourceCreationOptions()
                req.addResource(with: .photo, fileURL: photoURL, options: opt)
                if let mv = r.movieFile {
                    req.addResource(with: .pairedVideo, fileURL: mv, options: opt)
                }
            }) { ok, err in
                let thumb = UIImage(contentsOfFile: photoURL.path)
                if photoURL != r.photoFile { try? FileManager.default.removeItem(at: photoURL) }
                try? FileManager.default.removeItem(at: r.photoFile)
                if let mv = r.movieFile { try? FileManager.default.removeItem(at: mv) }
                DispatchQueue.main.async {
                    self.busy = false
                    if ok {
                        Crumbs.clear()
                        self.shotCount += 1
                        self.lastWasLive = isLive
                        if let t = thumb { self.lastPhoto = t }
                        self.show(isLive ? "实况已存入相册" : "已存入相册")
                    } else {
                        self.show("保存失败：\(err?.localizedDescription ?? "未知原因")")
                    }
                }
            }
        }
    }

    private func saveVideo(_ url: URL) {
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { [weak self] st in
            guard let self = self else { return }
            guard st == .authorized || st == .limited else {
                DispatchQueue.main.async { self.show("相册没给权限，视频存不进去") }
                return
            }
            PHPhotoLibrary.shared().performChanges({
                PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: url)
            }) { ok, err in
                try? FileManager.default.removeItem(at: url)
                DispatchQueue.main.async {
                    if ok { self.show("视频已存入相册") }
                    else { self.show("视频保存失败：\(err?.localizedDescription ?? "未知原因")") }
                }
            }
        }
    }

    // MARK: - 提示

    func show(_ s: String) {
        DispatchQueue.main.async {
            self.toast = s
            self.toastTimer?.invalidate()
            self.toastTimer = Timer.scheduledTimer(withTimeInterval: 1.8, repeats: false) { [weak self] _ in
                DispatchQueue.main.async {
                    if self?.toast == s { self?.toast = "" }
                }
            }
        }
    }
}

// MARK: - 录像回调

extension CameraEngine: AVCaptureFileOutputRecordingDelegate {
    func fileOutput(_ output: AVCaptureFileOutput,
                    didFinishRecordingTo outputFileURL: URL,
                    from connections: [AVCaptureConnection],
                    error: Error?) {
        recTimer?.invalidate()
        recTimer = nil
        DispatchQueue.main.async {
            self.recording = false
            self.recSeconds = 0
        }
        let nsErr = error as NSError?
        let fine = (nsErr?.userInfo[AVErrorRecordingSuccessfullyFinishedKey] as? Bool) ?? (error == nil)
        if fine {
            saveVideo(outputFileURL)
        } else {
            try? FileManager.default.removeItem(at: outputFileURL)
            show("录制失败：\(error?.localizedDescription ?? "未知原因")")
        }
    }
}
