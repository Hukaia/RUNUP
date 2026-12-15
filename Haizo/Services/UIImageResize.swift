import UIKit

extension UIImage {
    /// Downscales so the longer side is at most `maxDimension`, preserving aspect ratio — never
    /// upscales a smaller source image. Used before storing a picked profile photo: the picker
    /// hands back full camera-resolution images, and only a thumbnail is ever actually displayed.
    ///
    /// `echelle` : l'échelle de l'image rendue. Sans elle, celle de l'écran (×3 sur un iPhone
    /// récent), donc `maxDimension` en POINTS : 1 800 points font 5 400 pixels. Passer 1 pour que
    /// `maxDimension` soit un nombre de pixels.
    func resized(maxDimension: CGFloat, echelle: CGFloat? = nil) -> UIImage {
        let longerSide = max(size.width, size.height)
        guard longerSide > maxDimension else { return self }
        let scale = maxDimension / longerSide
        let newSize = CGSize(width: size.width * scale, height: size.height * scale)
        let format = UIGraphicsImageRendererFormat.default()
        if let echelle { format.scale = echelle }
        let renderer = UIGraphicsImageRenderer(size: newSize, format: format)
        return renderer.image { _ in draw(in: CGRect(origin: .zero, size: newSize)) }
    }
}
