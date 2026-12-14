import UIKit
import SwiftUI

enum DisplayImageSource {
    case custom(UIImage)
    case system(String)
    case placeholder
}

extension DisplayImageSource {
    var isCustom: Bool {
        if case .custom = self { return true }
        return false
    }

    nonisolated func dominantColor(placeholderName: String) -> Color? {
        let uiImage: UIImage? = switch self {
        case .custom(let img):  img
        case .system(let name): UIImage(named: name)
        case .placeholder:      UIImage(named: placeholderName)
        }
        return uiImage?.dominantColor().map { Color($0) }
    }

    @ViewBuilder
    func view(placeholder: String) -> some View {
        switch self {
        case .custom(let uiImage): Image(uiImage: uiImage).resizable()
        case .system(let name):    Image(decorative: name).resizable()
        case .placeholder:         Image(decorative: placeholder).resizable()
        }
    }
}

// MARK: - Cocktail image providing

protocol CocktailImageProviding {
    var imageData: Data? { get }
    var imageName: String? { get }
}

extension CocktailImageProviding {
    var displayImage: DisplayImageSource {
        if let data = imageData, let uiImage = CocktailPhotoCache.image(for: data) {
            return .custom(uiImage)
        }
        if let name = imageName, UIImage(named: "Cocktail/" + name) != nil {
            return .system("Cocktail/" + name)
        }
        return .placeholder
    }
}

/// Decoded cocktail photos keyed by their stored bytes, so views can read
/// `displayImage` in `body` without decoding the photo on every update.
private enum CocktailPhotoCache {
    static let cache: NSCache<NSData, UIImage> = {
        let cache = NSCache<NSData, UIImage>()
        cache.countLimit = 100
        return cache
    }()

    static func image(for data: Data) -> UIImage? {
        let key = data as NSData
        if let cached = cache.object(forKey: key) { return cached }
        guard let image = downsampled(data) else { return nil }
        cache.setObject(image, forKey: key)
        return image
    }

    /// Photos are stored at camera resolution but never shown larger than
    /// about 200 pt, so decode a display-sized thumbnail instead of the original.
    private static func downsampled(_ data: Data, maxPixelSize: Int = 600) -> UIImage? {
        let sourceOptions = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let source = CGImageSourceCreateWithData(data as CFData, sourceOptions) else { return nil }
        let options = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize
        ] as CFDictionary
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options) else { return nil }
        return UIImage(cgImage: cgImage)
    }
}

extension Cocktail: CocktailImageProviding {}

extension Cocktail {
    /// The drink colour behind the artwork, from the photo or the glass illustration.
    var artworkTint: Color? { displayImage.dominantColor(placeholderName: glass.imageNameFilled) }
}

extension CocktailDraft {
    var artworkTint: Color? { displayImage.dominantColor(placeholderName: glass.imageNameFilled) }
}
extension CocktailDraft: CocktailImageProviding {}
extension CocktailDTO: CocktailImageProviding {
    var imageData: Data? { nil }
}

// MARK: - Ingredient image providing

protocol IngredientImageProviding {
    var id: String { get }
    var imageName: String? { get }
}

extension IngredientImageProviding {
    var displayImage: DisplayImageSource {
        let assetName = "Ingredient/" + (imageName ?? id)
        if UIImage(named: assetName) != nil {
            return .system(assetName)
        }
        return .placeholder
    }
}

extension Ingredient: IngredientImageProviding {}
extension IngredientDraft: IngredientImageProviding {}
