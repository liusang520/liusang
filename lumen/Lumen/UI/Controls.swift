import SwiftUI
import UIKit

// MARK: - 顶栏

struct TopBar: View {
    @ObservedObject var cam: CameraEngine
    @Binding var flash: FlashSetting
    @Binding var quality: QualityMode
    @Binding var grid: Bool
    @Binding var timerSel: Int
    @Binding var showPro: Bool
    let videoMode: Bool

    private var timerText: String {
        timerSel == 0 ? "计时" : "\(timerSel)s"
    }

    private var u: CGFloat { DeviceProfile.scale }

    var body: some View {
        HStack(spacing: 8) {
            if cam.hasFlash {
                SymbolButton(symbol: flash.symbol,
                             fallback: flash.rawValue,
                             active: flash != .off,
                             action: {
                    flash = flash.next
                    cam.flash = flash
                    cam.show(flash.label)
                    Haptics.light()
                })
            }

            SymbolButton(symbol: "timer",
                         fallback: timerText,
                         active: timerSel > 0,
                         badge: timerSel > 0 ? "\(timerSel)" : nil,
                         action: {
                if timerSel == 0 { timerSel = 3 }
                else if timerSel == 3 { timerSel = 10 }
                else { timerSel = 0 }
                Haptics.light()
            })

            SymbolButton(symbol: "square.grid.3x3",
                         fallback: "格",
                         active: grid,
                         action: {
                grid.toggle()
                Haptics.light()
            })

            Spacer()

            Button(action: {
                if videoMode {
                    cam.show("录像模式下不拍实况")
                    return
                }
                cam.toggleLive()
            }) {
                HStack(spacing: 4) {
                    Image(systemName: cam.liveOn ? "circle.fill" : "circle")
                        .font(.system(size: 6 * u, weight: .bold))
                    Text("LIVE")
                        .font(.system(size: 11 * u, weight: .bold))
                        .tracking(0.6)
                }
                .foregroundColor(cam.liveOn ? Theme.ink : Theme.sub)
                .padding(.horizontal, 8 * u)
                .padding(.vertical, 5 * u)
                .background(Capsule().fill(cam.liveOn ? Theme.live : Color.black.opacity(0.34)))
                .overlay(Capsule().stroke(Color.white.opacity(cam.liveOn ? 0 : 0.12), lineWidth: 0.8))
                .opacity(videoMode ? 0.35 : 1)
            }
            .buttonStyle(.plain)

            Button(action: {
                quality = quality.next
                cam.quality = quality
                cam.show(quality == .fast ? "极速：按下就拍，不做多帧合成" : "画质：多帧合成，出片会慢一点")
                Haptics.light()
            }) {
                HStack(spacing: 4) {
                    Circle()
                        .fill(quality == .fast ? Theme.mint : Theme.warn)
                        .frame(width: 5, height: 5)
                    Text(quality.rawValue)
                        .font(.system(size: 12 * u, weight: .semibold))
                        .foregroundColor(Theme.text)
                }
                .padding(.horizontal, 9 * u)
                .padding(.vertical, 6 * u)
                .background(RoundedRectangle(cornerRadius: 8 * u).fill(Color.black.opacity(0.34)))
                .overlay(RoundedRectangle(cornerRadius: 8 * u).stroke(Color.white.opacity(0.10), lineWidth: 0.8))
            }
            .buttonStyle(.plain)

            if videoMode && cam.supports4K {
                Button(action: { cam.toggle4K() }) {
                    Text("4K")
                        .font(.system(size: 11 * u, weight: .heavy))
                        .foregroundColor(cam.video4K ? Theme.ink : Theme.text)
                        .padding(.horizontal, 8 * u)
                        .padding(.vertical, 6 * u)
                        .background(RoundedRectangle(cornerRadius: 8 * u)
                            .fill(cam.video4K ? Theme.mint : Color.black.opacity(0.34)))
                        .overlay(RoundedRectangle(cornerRadius: 8 * u)
                            .stroke(Color.white.opacity(cam.video4K ? 0 : 0.10), lineWidth: 0.8))
                }
                .buttonStyle(.plain)
            }

            SymbolButton(symbol: "slider.horizontal.3",
                         fallback: "手动",
                         active: showPro,
                         action: {
                withAnimation(.easeOut(duration: 0.18)) { showPro.toggle() }
                Haptics.light()
            })
        }
    }
}

// MARK: - 镜头档位

struct ZoomChips: View {
    let chips: [Double]
    let active: Double
    let zoomFactor: CGFloat
    let action: (Double) -> Void

    private var u: CGFloat { DeviceProfile.scale }

    var body: some View {
        HStack(spacing: 4 * u) {
            ForEach(chips, id: \.self) { v in
                Button(action: { action(v) }) {
                    Text(label(v))
                        .font(.system(size: (v == active ? 12 : 11) * u,
                                      weight: .semibold,
                                      design: .rounded))
                        .foregroundColor(v == active ? Theme.ink : Theme.text)
                        .frame(width: (v == active ? 34 : 30) * u, height: 26 * u)
                        .background(
                            Circle()
                                .fill(v == active ? Theme.mint : Color.black.opacity(0.4))
                        )
                        .overlay(
                            Circle().stroke(Color.white.opacity(v == active ? 0 : 0.16), lineWidth: 0.9)
                        )
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
            }
            if zoomFactor > 2.4 {
                Text(String(format: "%.1f×", Double(zoomFactor)))
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundColor(Theme.mint)
                    .padding(.leading, 2)
            }
        }
    }

    private func label(_ v: Double) -> String {
        if v == 0.5 { return ".5" }
        if v == 1.0 { return "1×" }
        return "\(Int(v))×"
    }
}

// MARK: - 模式条

struct ModeBar: View {
    @Binding var mode: CaptureMode

    private var u: CGFloat { DeviceProfile.scale }

    var body: some View {
        HStack(spacing: 18 * u) {
            ForEach(CaptureMode.allCases) { m in
                Button(action: {
                    mode = m
                    Haptics.light()
                }) {
                    Text(m.rawValue)
                        .font(.system(size: (mode == m ? 14 : 12) * u,
                                      weight: mode == m ? .bold : .medium))
                        .foregroundColor(mode == m ? Theme.mint : Theme.sub)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

// MARK: - 快门

struct ShutterButton: View {
    let recording: Bool
    let enabled: Bool
    let holdEnabled: Bool
    let onTap: () -> Void
    let onHoldStart: () -> Void
    let onHoldEnd: () -> Void

    @State private var pressAt: Date? = nil
    @State private var armed = false

    private var u: CGFloat { DeviceProfile.scale }

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.white.opacity(0.30), lineWidth: 3)
                .frame(width: 80 * u, height: 80 * u)
            if recording {
                RoundedRectangle(cornerRadius: 7 * u)
                    .fill(Color(red: 0.90, green: 0.24, blue: 0.22))
                    .frame(width: 30 * u, height: 30 * u)
            } else {
                Circle()
                    .fill(Color.white)
                    .frame(width: 65 * u, height: 65 * u)
            }
            Circle()
                .stroke(recording ? Color(red: 0.90, green: 0.24, blue: 0.22) : Color.black.opacity(0.12),
                        lineWidth: 1)
                .frame(width: 65 * u, height: 65 * u)
        }
        .opacity(enabled ? 1.0 : 0.4)
        .contentShape(Circle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    guard enabled else { return }
                    if pressAt == nil {
                        pressAt = Date()
                        armed = false
                        Haptics.light()
                        if holdEnabled {
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                                if let t = pressAt,
                                   Date().timeIntervalSince(t) >= 0.42,
                                   !armed {
                                    armed = true
                                    onHoldStart()
                                }
                            }
                        }
                    }
                }
                .onEnded { _ in
                    guard enabled else { return }
                    let held = pressAt.map { Date().timeIntervalSince($0) } ?? 0
                    pressAt = nil
                    if armed {
                        armed = false
                        onHoldEnd()
                    } else if !holdEnabled || held < 0.44 {
                        onTap()
                    }
                }
        )
    }
}

// MARK: - 左下缩略图

struct ThumbButton: View {
    let image: UIImage?
    let count: Int
    let live: Bool
    let action: () -> Void

    private var u: CGFloat { DeviceProfile.scale }

    var body: some View {
        Button(action: action) {
            ZStack {
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color.black.opacity(0.4))
                if let img = image {
                    Image(uiImage: img)
                        .resizable()
                        .scaledToFill()
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                } else {
                    Image(systemName: "photo.on.rectangle")
                        .font(.system(size: 16))
                        .foregroundColor(Theme.sub)
                }
            }
            .frame(width: 46 * u, height: 46 * u)
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(Color.white.opacity(0.22), lineWidth: 0.9)
            )
            .overlay(alignment: .topLeading) {
                if live && image != nil {
                    Text("LIVE")
                        .font(.system(size: 7, weight: .heavy))
                        .foregroundColor(Theme.ink)
                        .padding(.horizontal, 3)
                        .padding(.vertical, 1)
                        .background(Capsule().fill(Theme.live))
                        .offset(x: -3, y: -3)
                }
            }
            .overlay(alignment: .bottomTrailing) {
                if count > 0 {
                    Text("\(count)")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(Theme.ink)
                        .padding(.horizontal, 4)
                        .padding(.vertical, 1)
                        .background(Capsule().fill(Theme.mint))
                        .offset(x: 4, y: 4)
                }
            }
        }
        .buttonStyle(.plain)
        .disabled(image == nil)
    }
}

// MARK: - 录像角标

struct RecordBadge: View {
    let seconds: Double

    private var text: String {
        let s = Int(seconds)
        return String(format: "%02d:%02d", s / 60, s % 60)
    }

    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(Color(red: 0.92, green: 0.24, blue: 0.22))
                .frame(width: 7, height: 7)
            Text(text)
                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                .foregroundColor(.white)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(Capsule().fill(Color.black.opacity(0.6)))
    }
}
