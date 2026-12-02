import AppKit
import CoreImage
import CoreImage.CIFilterBuiltins

/// Renders a QR code locally with Core Image.
enum QRCode {
    /// A crisp, unscaled QR code image (one pixel per module plus the quiet zone). Draw it with
    /// `.interpolation(.none)` so it stays sharp at any size. Dark modules on a light ground, as scanners expect.
    static func image(for string: String) -> NSImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(string.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage else { return nil }

        let colored = output.applyingFilter(
            "CIFalseColor",
            parameters: [
                "inputColor0": CIColor(cgColor: Theme.gray950.cgColor),
                "inputColor1": CIColor(cgColor: Theme.gray50.cgColor),
            ])
        let context = CIContext(options: [.useSoftwareRenderer: false])
        guard let cgImage = context.createCGImage(colored, from: colored.extent) else { return nil }
        return NSImage(cgImage: cgImage, size: NSSize(width: cgImage.width, height: cgImage.height))
    }
}
