import SwiftUI
import UIKit

// MARK: - 九宫格

struct GridOverlay: View {
    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            Path { p in
                for i in 1...2 {
                    let x = w * CGFloat(i) / 3.0
                    p.move(to: CGPoint(x: x, y: 0))
                    p.addLine(to: CGPoint(x: x, y: h))
                    let y = h * CGFloat(i) / 3.0
                    p.move(to: CGPoint(x: 0, y: y))
                    p.addLine(to: CGPoint(x: w, y: y))
                }
            }
            .stroke(Color.white.opacity(0.20), lineWidth: 0.7)
        }
        .ignoresSafeArea()
    }
}

// MARK: - 水平仪

struct LevelBar: View {
    let roll: Double

    private var level: Bool { abs(roll) < 0.020 }

    var body: some View {
        ZStack {
            // 固定基准
            Rectangle()
                .fill(Color.white.opacity(0.18))
                .frame(width: 132, height: 1)
            // 随手机倾斜的那根
            ZStack {
                Rectangle()
                    .fill(level ? Theme.mint : Color.white.opacity(0.85))
                    .frame(width: 132, height: level ? 2 : 1.4)
                HStack {
                    Rectangle().fill(level ? Theme.mint : Color.white.opacity(0.85))
                        .frame(width: 1.4, height: 7)
                    Spacer()
                    Rectangle().fill(level ? Theme.mint : Color.white.opacity(0.85))
                        .frame(width: 1.4, height: 7)
                }
                .frame(width: 132)
            }
            .rotationEffect(.degrees(roll * 180.0 / Double.pi))
            .animation(.linear(duration: 0.06), value: roll)

            // 中心缺口
            Rectangle()
                .fill(Color.black.opacity(0.55))
                .frame(width: 10, height: 3)
        }
        .frame(height: 12)
        .opacity(level ? 1.0 : 0.55)
    }
}

// MARK: - 对焦框

struct FocusReticle: View {
    @State private var scale: CGFloat = 1.25

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 3)
                .stroke(Theme.mint, lineWidth: 1.3)
                .frame(width: 74, height: 74)
            // 四角加粗
            ForEach(0..<4, id: \.self) { i in
                Rectangle()
                    .fill(Theme.mint)
                    .frame(width: 12, height: 2)
                    .offset(x: (i % 2 == 0 ? -37 : 37), y: (i < 2 ? -37 : 37))
            }
        }
        .scaleEffect(scale)
        .onAppear {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.6)) { scale = 1.0 }
        }
    }
}

// MARK: - AE/AF 锁定框

struct LockReticle: View {
    var body: some View {
        VStack(spacing: 3) {
            Text("AE/AF")
                .font(.system(size: 9, weight: .heavy))
                .foregroundColor(Theme.live)
                .padding(.horizontal, 4)
                .padding(.vertical, 1)
                .background(Capsule().fill(Color.black.opacity(0.55)))
            RoundedRectangle(cornerRadius: 2)
                .stroke(Theme.live, lineWidth: 1.6)
                .frame(width: 74, height: 74)
            Text("已锁定")
                .font(.system(size: 9, weight: .semibold))
                .foregroundColor(Theme.live)
        }
    }
}

// MARK: - 图标按钮（SF Symbol 不存在时退回文字）

struct SymbolButton: View {
    let symbol: String
    let fallback: String
    var active: Bool = false
    var badge: String? = nil
    let action: () -> Void

    private var hasSymbol: Bool {
        UIImage(systemName: symbol) != nil
    }

    private var u: CGFloat { DeviceProfile.scale }

    var body: some View {
        Button(action: action) {
            ZStack(alignment: .topTrailing) {
                Group {
                    if hasSymbol {
                        Image(systemName: symbol)
                            .font(.system(size: 16 * u, weight: .semibold))
                    } else {
                        Text(fallback)
                            .font(.system(size: 11 * u, weight: .semibold))
                    }
                }
                .foregroundColor(active ? Theme.ink : Theme.text)
                .frame(width: 38 * u, height: 30 * u)
                .background(
                    RoundedRectangle(cornerRadius: 9 * u)
                        .fill(active ? Theme.mint : Color.black.opacity(0.34))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 9 * u)
                        .stroke(Color.white.opacity(active ? 0 : 0.10), lineWidth: 0.8)
                )

                if let b = badge {
                    Text(b)
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(Theme.ink)
                        .padding(.horizontal, 3)
                        .padding(.vertical, 1)
                        .background(Capsule().fill(Theme.mint))
                        .offset(x: 5, y: -5)
                }
            }
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 顶部小提示

struct TopToast: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 13, weight: .medium))
            .foregroundColor(Theme.text)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(Capsule().fill(Color.black.opacity(0.62)))
            .overlay(Capsule().stroke(Color.white.opacity(0.10), lineWidth: 0.8))
    }
}
