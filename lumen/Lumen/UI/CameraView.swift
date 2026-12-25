import SwiftUI
import UIKit

struct CameraView: View {
    @StateObject private var cam = CameraEngine()
    @StateObject private var level = LevelSensor()

    @State private var mode: CaptureMode = .photo
    @State private var flash: FlashSetting = .off
    @State private var quality: QualityMode = .fast
    @State private var showPro = false
    @State private var showReview = false
    @State private var focusPt: CGPoint? = nil
    @State private var focusTick = 0
    @State private var countdown = 0
    @State private var pinchBase: CGFloat = 1

    @AppStorage("lumen.grid") private var grid = true
    @AppStorage("lumen.mirror") private var mirror = true
    @AppStorage("lumen.timer") private var timerSel = 0

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            CameraPreview(session: cam.session, proxy: cam.proxy)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .gesture(tapGesture)
                .simultaneousGesture(pinchGesture)

            if grid {
                GridOverlay()
                    .allowsHitTesting(false)
            }

            VStack {
                LevelBar(roll: level.roll)
                    .padding(.top, 122)
                Spacer()
            }
            .allowsHitTesting(false)

            if let p = focusPt {
                FocusReticle()
                    .position(p)
                    .allowsHitTesting(false)
            }

            // 操作层
            VStack(spacing: 0) {
                TopBar(cam: cam,
                       flash: $flash,
                       quality: $quality,
                       grid: $grid,
                       timerSel: $timerSel,
                       showPro: $showPro)
                    .padding(.horizontal, 12)
                    .padding(.top, 54)

                if cam.recording {
                    RecordBadge(seconds: cam.recSeconds)
                        .padding(.top, 8)
                }

                Spacer(minLength: 0)

                if showPro {
                    ProPanel(cam: cam)
                        .padding(.horizontal, 10)
                        .padding(.bottom, 8)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }

                bottomBar
                    .padding(.bottom, 22)
            }

            if countdown > 0 {
                Text("\(countdown)")
                    .font(.system(size: 92, weight: .thin, design: .rounded))
                    .foregroundColor(.white)
                    .shadow(color: .black.opacity(0.5), radius: 12)
            }

            if !cam.toast.isEmpty {
                VStack {
                    Spacer()
                    TopToast(text: cam.toast)
                        .padding(.bottom, showPro ? 300 : 190)
                }
                .transition(.opacity)
                .allowsHitTesting(false)
            }

            if cam.denied {
                deniedLayer
            }
        }
        .background(Color.black)
        .sheet(isPresented: $showReview) {
            PhotoReview(image: cam.lastPhoto)
        }
        .onAppear {
            cam.flash = flash
            cam.quality = quality
            cam.mirrorFront = mirror
            cam.start()
        }
        .onDisappear { cam.stop() }
        .onChange(of: mirror) { v in cam.mirrorFront = v }
        .onChange(of: mode) { m in
            if m == .video { cam.setTorch(false) }
            showPro = false
            cam.applyPreset(video: m == .video)
        }
    }

    // MARK: - 底栏

    private var bottomBar: some View {
        VStack(spacing: 14) {
            ModeBar(mode: $mode)

            ZoomChips(chips: cam.chips,
                      active: cam.chipActive,
                      zoomFactor: cam.zoom) { v in
                cam.selectChip(v)
                pinchBase = CGFloat(max(1.0, v))
                Haptics.light()
            }

            HStack {
                ThumbButton(image: cam.lastPhoto, count: cam.shotCount) {
                    if cam.lastPhoto != nil { showReview = true }
                }
                .frame(width: 56, alignment: .leading)

                Spacer()

                ShutterButton(recording: cam.recording,
                              enabled: cam.ready,
                              holdEnabled: mode == .photo) {
                    fireShutter()
                } onHoldStart: {
                    if mode == .photo { cam.startBurst() }
                } onHoldEnd: {
                    cam.stopBurst()
                }
                .frame(width: 88)

                Spacer()

                Button(action: {
                    cam.flip()
                    pinchBase = 1
                    Haptics.tap()
                }) {
                    ZStack {
                        Circle().fill(Color.black.opacity(0.4)).frame(width: 46, height: 46)
                        Image(systemName: "arrow.triangle.2.circlepath.camera")
                            .font(.system(size: 17, weight: .medium))
                            .foregroundColor(Theme.text)
                    }
                    .overlay(Circle().stroke(Color.white.opacity(0.18), lineWidth: 0.9))
                }
                .buttonStyle(.plain)
                .frame(width: 56, alignment: .trailing)
            }
            .padding(.horizontal, 26)
        }
    }

    // MARK: - 手势

    private var tapGesture: some Gesture {
        DragGesture(minimumDistance: 0)
            .onEnded { v in
                guard !showPro, cam.ready else { return }
                focusPt = v.location
                if let l = cam.proxy.layer {
                    cam.focus(at: l.captureDevicePointConverted(fromLayerPoint: v.location))
                }
                let tick = focusTick + 1
                focusTick = tick
                Haptics.light()
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.3) {
                    if focusTick == tick { focusPt = nil }
                }
            }
    }

    private var pinchGesture: some Gesture {
        MagnificationGesture()
            .onChanged { v in
                cam.setZoom(pinchBase * v)
            }
            .onEnded { _ in
                pinchBase = max(1.0, cam.zoom)
            }
    }

    // MARK: - 快门

    private func fireShutter() {
        if mode == .video {
            cam.toggleRecording()
            Haptics.tap()
            return
        }
        if timerSel > 0 && countdown == 0 {
            countdown = timerSel
            tickCountdown()
        } else {
            cam.capture()
            Haptics.tap()
        }
    }

    private func tickCountdown() {
        guard countdown > 0 else { return }
        Haptics.light()
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            countdown -= 1
            if countdown > 0 {
                tickCountdown()
            } else {
                cam.capture()
                Haptics.ok()
            }
        }
    }

    // MARK: - 权限层

    private var deniedLayer: some View {
        VStack(spacing: 14) {
            Image(systemName: "camera.metering.unknown")
                .font(.system(size: 40, weight: .light))
                .foregroundColor(Theme.sub)
            Text("还没拿到摄像头权限")
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(Theme.text)
            Text("设置 → 轻摄 → 打开「相机」")
                .font(.system(size: 13))
                .foregroundColor(Theme.sub)
            HStack(spacing: 12) {
                Button(action: {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }) {
                    Text("去设置")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(Theme.ink)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 10)
                        .background(Capsule().fill(Theme.mint))
                }
                .buttonStyle(.plain)

                Button(action: { cam.recheckPermission() }) {
                    Text("重新检测")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(Theme.text)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 10)
                        .background(Capsule().fill(Color.white.opacity(0.12)))
                }
                .buttonStyle(.plain)
            }
            .padding(.top, 6)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black.opacity(0.92).ignoresSafeArea())
    }
}
