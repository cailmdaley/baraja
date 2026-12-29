import SwiftUI

/// The lettering, in one place.
public enum Letra {
    public static func titulo(_ s: CGFloat) -> Font { .custom("Luminari", size: s) }
    public static func texto(_ s: CGFloat) -> Font { .custom("Hoefler Text", size: s) }
    public static func cursiva(_ s: CGFloat) -> Font { .custom("HoeflerText-Italic", size: s) }
}
