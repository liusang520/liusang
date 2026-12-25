import Foundation
import UIKit
import CoreImage
import ImageIO
import UniformTypeIdentifiers

/// 只做一件事：给单张照片加一点「锐」。
/// 用系统自带的 CIUnsharpMask，半径小、强度低，避免白边和噪点被一起放大。
/// 任何一步失败都返回 nil，调用方退回原图 —— 绝不拿坏文件去存。
enum PhotoEnhancer {

    private static let context = CIContext(options: [.useSoftwareRenderer: false])

    static func sharpened(from url: URL) -> URL? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let cgImage = CGImageSourceCreateImageAtIndex(source, 0, nil),
              let filter = CIFilter(name: "CIUnsharpMask") else { return nil }

        let input = CIImage(cgImage: cgImage)
        filter.setValue(input, forKey: kCIInputImageKey)
        filter.setValue(1.4, forKey: kCIInputRadiusKey)
        filter.setValue(0.35, forKey: kCIInputIntensityKey)
        guard let output = filter.outputImage else { return nil }

        let space = cgImage.colorSpace ?? CGColorSpace(name: CGColorSpace.sRGB)
        guard let out = context.createCGImage(output,
                                              from: input.extent,
                                              format: .RGBA8,
                                              colorSpace: space) else { return nil }

        let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as CFDictionary?

        // HEIC 优先（体积小），编码不了再退回 JPEG
        if let u = write(out, props: props, type: .heic, quality: 0.96) { return u }
        return write(out, props: props, type: .jpeg, quality: 0.95)
    }

    private static func write(_ image: CGImage,
                              props: CFDictionary?,
                              type: UTType,
                              quality: CGFloat) -> URL? {
        let ext = type.preferredFilenameExtension ?? "jpg"
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("lumen_q_\(UUID().uuidString).\(ext)")

        guard let dest = CGImageDestinationCreateWithURL(url as CFURL,
                                                         type.identifier as CFString,
                                                         1, nil) else { return nil }

        var merged: [CFString: Any] = (props as? [CFString: Any]) ?? [:]
        merged[kCGImageDestinationLossyCompressionQuality] = quality

        CGImageDestinationAddImage(dest, image, merged as CFDictionary)
        if CGImageDestinationFinalize(dest) { return url }
        try? FileManager.default.removeItem(at: url)
        return nil
    }
}
