import SwiftUI

struct ProPanel: View {
    @ObservedObject var cam: CameraEngine

    private var shutterText: String {
        let d = cam.shutterStops[max(0, min(cam.shutterStops.count - 1, cam.shutterIdx))]
        if d >= 1 { return "\(d)\"" }
        return "1/\(d)"
    }

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 10) {
                Text("手动控制")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(Theme.text)
                Toggle("", isOn: Binding(
                    get: { cam.manual },
                    set: { v in
                        cam.manual = v
                        cam.applyManual()
                        Haptics.light()
                    }
                ))
                .labelsHidden()
                .toggleStyle(SwitchToggleStyle(tint: Theme.mint))
                .scaleEffect(0.82)

                Spacer()

                Button(action: {
                    cam.resetManual()
                    Haptics.light()
                }) {
                    Text("重置")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(Theme.sub)
                }
                .buttonStyle(.plain)
            }

            HStack(spacing: 10) {
                Text("锐化")
                    .font(.system(size: 12))
                    .foregroundColor(Theme.sub)
                Toggle("", isOn: Binding(
                    get: { cam.sharpen },
                    set: { _ in cam.toggleSharpen() }
                ))
                .labelsHidden()
                .toggleStyle(SwitchToggleStyle(tint: Theme.mint))
                .scaleEffect(0.78)
                Text("单张更利")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.sub)
                Spacer()
                Text("实况时不生效")
                    .font(.system(size: 10))
                    .foregroundColor(Theme.sub.opacity(0.8))
            }

            if !cam.manual {
                row(title: "曝光补偿",
                    value: String(format: "%+.1f", cam.ev),
                    binding: Binding(get: { cam.ev }, set: { cam.setEV($0) }),
                    range: -2.0...2.0,
                    step: 0.1,
                    onEdit: nil)
                Text("打开上面的开关可进入手动：ISO / 快门 / 白平衡 / 对焦")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.sub)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                row(title: "ISO",
                    value: "\(Int(cam.iso))",
                    binding: Binding(get: { cam.iso }, set: { cam.iso = $0 }),
                    range: max(1, cam.isoMin)...max(cam.isoMin + 1, cam.isoMax),
                    step: 1,
                    onEdit: { _ in cam.applyManual() })
                row(title: "快门",
                    value: shutterText,
                    binding: Binding(get: { Float(cam.shutterIdx) }, set: { cam.shutterIdx = Int($0.rounded()) }),
                    range: 0...Float(cam.shutterStops.count - 1),
                    step: 1,
                    onEdit: { _ in cam.applyManual() })
                row(title: "白平衡",
                    value: "\(Int(cam.wb))K",
                    binding: Binding(get: { cam.wb }, set: { cam.wb = $0 }),
                    range: 2800...8000,
                    step: 100,
                    onEdit: { _ in cam.applyManual() })
                HStack(spacing: 8) {
                    Text("对焦锁")
                        .font(.system(size: 12))
                        .foregroundColor(Theme.sub)
                    Slider(value: Binding(get: { cam.lensPos }, set: { v in
                        cam.lensPos = v
                        cam.focusLocked = true
                    }), in: 0...1, onEditingChanged: { _ in cam.applyManual() })
                    .accentColor(Theme.mint)
                    Text(cam.focusLocked ? "锁定" : "自动")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(cam.focusLocked ? Theme.mint : Theme.sub)
                        .frame(width: 32, alignment: .trailing)
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Theme.card.opacity(0.94))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(Color.white.opacity(0.08), lineWidth: 0.8)
        )
    }

    private func row(title: String,
                     value: String,
                     binding: Binding<Float>,
                     range: ClosedRange<Float>,
                     step: Float,
                     onEdit: ((Bool) -> Void)?) -> some View {
        HStack(spacing: 8) {
            Text(title)
                .font(.system(size: 12))
                .foregroundColor(Theme.sub)
                .frame(width: 52, alignment: .leading)
            Slider(value: binding, in: range, step: step, onEditingChanged: { editing in
                onEdit?(editing)
            })
            .accentColor(Theme.mint)
            Text(value)
                .font(.system(size: 11, weight: .medium, design: .monospaced))
                .foregroundColor(Theme.text)
                .frame(width: 52, alignment: .trailing)
        }
    }
}
