import ImageIO
import SwiftUI
import UIKit

enum Media: Identifiable {
    case art(Int)
    case photo(String)
    var id: String {
        switch self {
        case .art(let index): return "capa\(index)"
        case .photo(let file): return file
        }
    }
}

struct Cover: View {
    let index: Int
    var body: some View {
        GeometryReader { geo in
            let s = geo.size.width
            let day = index == 0
            let ink = Color(rgb: day ? 0x451A46 : 0xDAFBF0)
            ZStack {
                Color(rgb: day ? 0xFFBF80 : 0x192F68)
                Circle().fill(Color(rgb: day ? 0xDB422B : 0xBBABFC))
                    .frame(width: s * 0.56).offset(x: s * (day ? 0.07 : -0.12), y: -s * 0.02)
                Canvas { context, size in
                    for i in 0..<17 {
                        let y = s * (0.46 + CGFloat(i) * 0.036)
                        var path = Path()
                        path.move(to: CGPoint(x: 0, y: y))
                        path.addCurve(
                            to: CGPoint(x: s, y: y - s * 0.08),
                            control1: CGPoint(x: s * 0.46, y: y + s * (day ? -0.08 : 0.47)),
                            control2: CGPoint(x: s * 0.54, y: y - s * (day ? -0.18 : 0.40)))
                        context.stroke(path, with: .color(ink), lineWidth: s * (day ? 0.022 : 0.012))
                    }
                }
                VStack {
                    HStack {
                        Text("MARÉ\nALTA").font(.system(size: s * 0.123, weight: .black, design: .rounded))
                            .tracking(-s * 0.006)
                        Spacer()
                        Text(day ? "01 / A" : "02 / B").font(
                            .system(size: s * 0.064, weight: .bold, design: .monospaced))
                    }
                    Spacer()
                }.padding(s * 0.07).foregroundStyle(ink)
            }.clipped()
        }.aspectRatio(1, contentMode: .fit)
            .accessibilityLabel(
                index == 0 ? "Capa A, sol vermelho sobre ondas ameixa" : "Capa B, lua lilás e ondas no azul")
    }
}

enum Photos {
    static let folder = URL.applicationSupportDirectory.appending(path: "Imagens")
    static func removeAll() { try? FileManager.default.removeItem(at: folder) }
    static func store(_ data: Data) throws -> String {
        guard let cg = decode(data) else { throw LocalFailure.invalid }
        let name = UUID().uuidString + ".jpg"
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        guard let jpg = UIImage(cgImage: cg).jpegData(compressionQuality: 0.86) else {
            throw LocalFailure.invalid
        }
        try jpg.write(to: folder.appending(path: name), options: [.atomic, .completeFileProtection])
        return name
    }
    static func decode(_ data: Data) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 1600, kCGImageSourceShouldCacheImmediately: true,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }
}

actor PhotoCache {
    static let shared = PhotoCache()
    private let items = NSCache<NSString, UIImage>()
    init() {
        items.totalCostLimit = 32 * 1024 * 1024
        items.countLimit = 24
    }
    func get(_ file: String) -> UIImage? {
        if let value = items.object(forKey: file as NSString) { return value }
        guard let data = try? Data(contentsOf: Photos.folder.appending(path: file)),
            let cg = Photos.decode(data)
        else { return nil }
        let image = UIImage(cgImage: cg)
        items.setObject(image, forKey: file as NSString, cost: cg.bytesPerRow * cg.height)
        return image
    }
}
struct Photo: View {
    let file: String
    @State private var image: UIImage?
    @State private var failed = false
    var body: some View {
        Group {
            if let image {
                Image(uiImage: image).resizable().scaledToFit().accessibilityLabel("Foto anexada")
            } else if failed {
                Label("Foto indisponível", systemImage: "photo.badge.exclamationmark")
            } else {
                ProgressView()
            }
        }.task(id: file) {
            let value = await PhotoCache.shared.get(file)
            guard !Task.isCancelled else { return }
            image = value
            failed = value == nil
        }
    }
}
struct Gallery: View {
    let media: Media
    @Environment(\.dismiss) var dismiss
    var body: some View {
        NavigationStack {
            Group {
                switch media {
                case .art(let i): Cover(index: i)
                case .photo(let file): Photo(file: file)
                }
            }.frame(maxWidth: .infinity, maxHeight: .infinity).background(.black)
                .navigationTitle("Anexo").navigationBarTitleDisplayMode(.inline)
                .toolbar { Button("Fechar") { dismiss() } }
        }.preferredColorScheme(.dark)
    }
}
