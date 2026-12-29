import Foundation

extension Lengua {
    /// A text as it is read aloud: "+2/+1" is "más dos, más uno", a line of verse ends in a breath, and marks nobody pronounces are gone.
    public static func hablado(_ s: String) -> String {
        // A question word alone is a question.
        if ["qué", "quién", "dónde"].contains(s) { return "¿\(s.capitalized)?" }
        var t = s.replacingOccurrences(of: #"([^\p{P}\s])\n"#, with: "$1. ", options: .regularExpression).replacingOccurrences(of: "\n", with: " ")
        t = t.replacingOccurrences(of: #"([^\p{P}\s]) / "#, with: "$1, ", options: .regularExpression).replacingOccurrences(of: " / ", with: " ")
        t = t.replacingOccurrences(of: #"([+-]?(?:\d+|X))/([+-]?(?:\d+|X))"#, with: "$1, $2", options: .regularExpression)
            .replacingOccurrences(of: "+", with: "más ").replacingOccurrences(of: #"-(?=\d|X)"#, with: "menos ", options: .regularExpression)
            .replacingOccurrences(of: #"\bX\b"#, with: "equis", options: .regularExpression)
        for (n, w) in numeros.enumerated().reversed() { t = t.replacingOccurrences(of: #"\b\#(n)\b"#, with: w, options: .regularExpression) }
        // Asides and dialogue dashes are pauses.
        t = t.replacingOccurrences(of: #"\s*\(([^)]*)\)"#, with: ", $1", options: .regularExpression)
            .replacingOccurrences(of: #"([.!?…,]) ?—"#, with: "$1 ", options: .regularExpression).replacingOccurrences(of: #" —"#, with: ", ", options: .regularExpression)
            .replacingOccurrences(of: #"[«»“”"—]"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: #"…(?=\?)"#, with: "", options: .regularExpression).replacingOccurrences(of: #"^…\s*"#, with: "", options: .regularExpression)
        return t.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression).trimmingCharacters(in: .whitespaces)
    }
}
