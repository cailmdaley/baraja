import CoreText
import SwiftUI

/// The lettering, in one place. Titles are in Almendra Bold, by Ana Sanfelippo (SIL Open Font License), bundled in `Letras`.
public enum Letra {
    /// Registered with the system the first time a title is drawn.
    private static let almendra: String = {
        CTFontManagerRegisterFontsForURL(Bundle.module.url(forResource: "Letras/Almendra-Bold", withExtension: "ttf")! as CFURL, .process, nil)
        return "Almendra-Bold"
    }()
    /// Almendra is small for its size, so it is set a little larger than asked.
    public static func titulo(_ s: CGFloat) -> Font { .custom(almendra, fixedSize: s * 1.12) }
    public static func texto(_ s: CGFloat) -> Font { .custom("Hoefler Text", fixedSize: s) }
    public static func cursiva(_ s: CGFloat) -> Font { .custom("HoeflerText-Italic", fixedSize: s) }
}
