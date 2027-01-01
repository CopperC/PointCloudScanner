import RealityGeometryCore
import SwiftUI

public extension SemanticClass {
    var swiftUIColor: Color {
        let c = rgbColor
        return Color(
            red: Double(c.x) / 255.0,
            green: Double(c.y) / 255.0,
            blue: Double(c.z) / 255.0
        )
    }
}
