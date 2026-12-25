import SwiftUI

struct PhotoReview: View {
    let image: UIImage?
    let live: Bool
    @Environment(\.presentationMode) private var presentation

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if let img = image {
                Image(uiImage: img)
                    .resizable()
                    .scaledToFit()
                    .ignoresSafeArea(edges: .top)
            } else {
                Text("还没有照片")
                    .foregroundColor(Theme.sub)
            }

            VStack {
                HStack {
                    Spacer()
                    Button(action: { presentation.wrappedValue.dismiss() }) {
                        Image(systemName: "xmark")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(.white)
                            .frame(width: 34, height: 34)
                            .background(Circle().fill(Color.black.opacity(0.5)))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 16)
                .padding(.top, 14)

                Spacer()

                if live {
                    HStack(spacing: 5) {
                        Image(systemName: "circle.fill")
                            .font(.system(size: 6))
                        Text("实况照片 · 相册里长按可播放")
                            .font(.system(size: 12, weight: .medium))
                    }
                    .foregroundColor(Theme.live)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(Color.black.opacity(0.55)))
                    .padding(.bottom, 6)
                }

                Text("已经自动存进相册了")
                    .font(.system(size: 12))
                    .foregroundColor(Theme.sub)
                    .padding(.bottom, 26)
            }
        }
    }
}
