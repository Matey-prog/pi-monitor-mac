import SwiftUI

extension Color {
    static var platformPlaceholder: Color { Color(nsColor: .placeholderTextColor) }
    static var platformGroupedBackground: Color { Color(nsColor: .windowBackgroundColor) }
}
