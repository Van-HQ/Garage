import CarPlay
import SwiftUI
import UIKit
import GarageCore

/// Draws one dial as a picture, for a button in CarPlay's grid template.
/// CarPlay allows no custom views, so the gauge has to arrive as an image.
enum GaugeImage {
    static func draw(_ gauge: CarPlayGauge, size: CGSize, scale: CGFloat) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        let side = min(size.width, size.height)
        let image = UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format).image { _ in
            let line = side * 0.095
            let center = CGPoint(x: side / 2, y: side / 2)
            let radius = (side - line) / 2
            let start = CGFloat.pi * 0.75
            let sweep = CGFloat.pi * 1.5

            func arc(_ fraction: CGFloat, _ color: UIColor) {
                let path = UIBezierPath(arcCenter: center, radius: radius, startAngle: start,
                                        endAngle: start + sweep * fraction, clockwise: true)
                path.lineWidth = line
                path.lineCapStyle = .round
                color.setStroke()
                path.stroke()
            }
            // Mid grey, so the empty part shows on both light and dark car screens.
            arc(1, UIColor(white: 0.5, alpha: 0.35))
            if gauge.fraction > 0 { arc(CGFloat(gauge.fraction), color(gauge.tone)) }

            func text(_ string: String, size: CGFloat, weight: UIFont.Weight, color: UIColor, middle: CGFloat) {
                let attributes: [NSAttributedString.Key: Any] = [
                    .font: UIFont.monospacedDigitSystemFont(ofSize: size, weight: weight),
                    .foregroundColor: color,
                ]
                let measured = (string as NSString).size(withAttributes: attributes)
                (string as NSString).draw(at: CGPoint(x: center.x - measured.width / 2, y: middle - measured.height / 2),
                                          withAttributes: attributes)
            }
            text(gauge.value, size: side * (gauge.value.count > 3 ? 0.22 : 0.26), weight: .bold,
                 color: UIColor.label, middle: side * 0.49)
            text(gauge.unit, size: side * 0.14, weight: .semibold, color: UIColor.secondaryLabel, middle: side * 0.86)
        }
        return image.withRenderingMode(.alwaysOriginal)
    }

    /// The same dial for a light and a dark car screen, so the numbers stay readable on either.
    static func adaptive(_ gauge: CarPlayGauge, size: CGSize, scale: CGFloat) -> UIImage {
        let asset = UIImageAsset()
        for style in [UIUserInterfaceStyle.light, .dark] {
            let traits = UITraitCollection { $0.userInterfaceStyle = style; $0.displayScale = scale }
            var image = UIImage()
            traits.performAsCurrent { image = draw(gauge, size: size, scale: scale) }
            asset.register(image, with: traits)
        }
        return asset.image(with: UITraitCollection { $0.userInterfaceStyle = .dark; $0.displayScale = scale })
    }

    private static func color(_ tone: CarPlayGauge.Tone) -> UIColor {
        switch tone {
        case .idle: .clear
        case .live: UIColor(Theme.accent)
        case .good: UIColor(Theme.statusOK)
        case .cold: UIColor(red: 0.30, green: 0.60, blue: 1, alpha: 1)
        case .warning: UIColor(Theme.statusSoon)
        case .danger: UIColor(Theme.statusOverdue)
        }
    }
}

/// A coloured icon for a CarPlay list row.
enum RowIcon {
    /// CarPlay drops the tint from an SF Symbol it is handed, which leaves it black,
    /// so the coloured symbol is drawn into a plain picture first.
    static func make(_ symbolName: String, color: Color, scale: CGFloat) -> UIImage? {
        let box = CPListItem.maximumImageSize
        let config = UIImage.SymbolConfiguration(pointSize: box.height * 0.7, weight: .semibold)
        guard let symbol = UIImage(systemName: symbolName, withConfiguration: config)?
            .withTintColor(UIColor(color), renderingMode: .alwaysOriginal) else { return nil }
        // Wide symbols (a car, say) shrink to fit instead of being cut off.
        let fit = min(1, box.width / symbol.size.width, box.height / symbol.size.height)
        let size = CGSize(width: symbol.size.width * fit, height: symbol.size.height * fit)
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        return UIGraphicsImageRenderer(size: box, format: format).image { _ in
            symbol.draw(in: CGRect(x: (box.width - size.width) / 2, y: (box.height - size.height) / 2,
                                   width: size.width, height: size.height))
        }.withRenderingMode(.alwaysOriginal)
    }
}
