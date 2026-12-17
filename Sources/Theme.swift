import SwiftUI

/// The tin itself: shortbread cream, jam, pistachio, custard, blueberry,
/// cocoa for text.
enum Tin {
    static let cream = Color(hex: 0xFFF6E8)
    static let paper = Color(hex: 0xFFFDF6)
    static let jam = Color(hex: 0xFF6B8A)
    static let jamDeep = Color(hex: 0xC94A68)
    static let pistachio = Color(hex: 0x6FD4A8)
    static let pistachioDeep = Color(hex: 0x3D8A68)
    static let custard = Color(hex: 0xFFC94D)
    static let custardDeep = Color(hex: 0x8A6A28)
    static let blueberry = Color(hex: 0x7C8CF0)
    static let blueberryDeep = Color(hex: 0x5A5F8F)
    static let apricot = Color(hex: 0xF09A6B)

    static let cocoa = Color(hex: 0x4A3328)
    static let cocoaSoft = Color(hex: 0x8A7468)
    static let cocoaFaint = Color(hex: 0xB3A091)
    static let hairline = Color(hex: 0xF2E7D8)

    /// Colours groups cycle through. Deliberately short — five distinct
    /// borders read as a system, twelve read as confetti.
    static let groupPalette: [Color] = [jam, pistachio, blueberry, custard, apricot]

    /// A group keeps its colour across launches.
    ///
    /// Swift seeds `hashValue` differently per process, so using it here
    /// would repaint everyone's library on every cold start. FNV-1a instead.
    static func colour(forGroup name: String) -> Color {
        groupPalette[Int(stableHash(name) % UInt64(groupPalette.count))]
    }

    private static func stableHash(_ string: String) -> UInt64 {
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        for byte in string.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x0000_0100_0000_01b3
        }
        return hash
    }
}

// MARK: - Shapes and type

extension Tin {
    /// Everything is round. These are the radii the designs use.
    enum Radius {
        static let tile: CGFloat = 26
        static let card: CGFloat = 22
        static let control: CGFloat = 20
        static let pill: CGFloat = 16
        static let thumb: CGFloat = 14
    }

    /// ponytail: SF Rounded instead of bundling Fredoka. It's one line, it's
    /// already on the device, it ships with Dynamic Type and every weight,
    /// and at UI sizes it reads almost identically. Bundle the real face
    /// only if the brand ends up hanging on it.
    static func rounded(_ style: Font.TextStyle, weight: Font.Weight = .regular) -> Font {
        .system(style, design: .rounded).weight(weight)
    }
}

extension View {
    /// The soft lift used on every white surface in the designs.
    func tinShadow(_ strength: Double = 1) -> some View {
        shadow(color: Tin.cocoa.opacity(0.08 * strength), radius: 10 * strength, y: 3 * strength)
    }
}

// MARK: - Hex

extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: 1
        )
    }
}
