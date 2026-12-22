import Foundation

/// A presentation-only translation of LineParser::exportFormelEditor. It never
/// evaluates numbers or changes the calculator's state. Valid original forms
/// retain the $$ / \over notation; tokens protect names and literal text.
enum NativeLatexFormatter {
    struct Options {
        var completeDocument = false
    }

    static func format(_ source: String, variables: [String] = [], functions: [String] = [],
                       options: Options = Options()) -> String {
        let normalized = source.replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .replacingOccurrences(of: "\u{2028}", with: "\n")
            .replacingOccurrences(of: "\u{2029}", with: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        var lines: [String] = []
        var comment = false
        for raw in normalized.components(separatedBy: "\n") {
            let wasComment = comment
            let line = removeConversion(raw, inComment: &comment)
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if !wasComment, trimmed.hasPrefix("="), !trimmed.hasPrefix("=>"),
               let last = lines.last, !last.trimmingCharacters(in: .whitespaces).isEmpty,
               !last.trimmingCharacters(in: .whitespaces).hasPrefix("//"),
               !last.trimmingCharacters(in: .whitespaces).hasPrefix("/*"),
               !last.trimmingCharacters(in: .whitespaces).hasPrefix("=>") {
                lines[lines.count - 1] += trimmed
            } else {
                lines.append(line)
            }
        }
        var renderer = Renderer(variables: Set(variables), functions: Set(functions))
        let body = normalized.isEmpty ? "" : lines.map { line in
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("=>"), !renderer.inComment { return "$$ \\text{" + escapeText(line) + "} $$" }
            return "$$ " + renderer.render(line) + " $$"
        }.joined(separator: "\n")
        guard options.completeDocument else { return body }
        return document(body)
    }

    static func document(_ fragment: String) -> String {
        return """
        \\documentclass{article}
        \\usepackage{fontspec}
        \\usepackage{amsmath,amssymb}
        \\begin{document}
        \(fragment)
        \\end{document}

        """
    }

    static func fragment(fromDocument text: String) -> String? {
        guard let begin = text.range(of: "\\begin{document}"),
              let end = text.range(of: "\\end{document}", options: .backwards), begin.upperBound <= end.lowerBound else { return nil }
        var fragment = String(text[begin.upperBound..<end.lowerBound])
        if fragment.hasPrefix("\n") { fragment.removeFirst() }
        if fragment.hasSuffix("\n") { fragment.removeLast() }
        return fragment
    }

    // Ignore conversion arrows inside comments or quoted strings. Unlike the
    // old substring replacement this cannot truncate a comment or literal.
    private static func removeConversion(_ source: String, inComment: inout Bool) -> String {
        let chars = Array(source)
        var index = 0
        var quote: Character?
        while index < chars.count {
            let pair = index + 1 < chars.count ? String(chars[index...index + 1]) : ""
            if inComment {
                if pair == "*/" { inComment = false; index += 2 } else { index += 1 }
                continue
            }
            if let current = quote {
                if chars[index] == "\\" { index += 2; continue }
                if chars[index] == current { quote = nil }
            } else if chars[index] == "\"" || chars[index] == "'" { quote = chars[index] }
            else if pair == "//" { break }
            else if pair == "/*" { inComment = true; index += 2; continue }
            else if pair == "->" || chars[index] == "→" { return String(chars[..<index]) }
            index += 1
        }
        return source
    }

    static func escapeText(_ text: String) -> String {
        text.map { character in
            switch character {
            case "\\": return "\\textbackslash{}"
            case "{": return "\\{"
            case "}": return "\\}"
            case "#", "$", "%", "&", "_": return "\\" + String(character)
            case "^": return "\\textasciicircum{}"
            case "~": return "\\textasciitilde{}"
            default: return String(character)
            }
        }.joined()
    }

    private static let greek: [Character: String] = [
        "α": "alpha", "β": "beta", "γ": "gamma", "δ": "delta", "ε": "epsilon", "ζ": "zeta", "η": "eta", "θ": "theta",
        "ι": "iota", "κ": "kappa", "λ": "lambda", "μ": "mu", "µ": "mu", "ν": "nu", "ξ": "xi", "π": "pi", "ρ": "rho",
        "σ": "sigma", "ς": "varsigma", "τ": "tau", "υ": "upsilon", "φ": "phi", "χ": "chi", "ψ": "psi", "ω": "omega",
        "Γ": "Gamma", "Δ": "Delta", "Θ": "Theta", "Λ": "Lambda", "Ξ": "Xi", "Π": "Pi", "Σ": "Sigma", "Υ": "Upsilon",
        "Φ": "Phi", "Ψ": "Psi", "Ω": "Omega", "ϑ": "vartheta", "ϕ": "varphi", "ϵ": "varepsilon"
    ]
    private static let greekRoman: [Character: String] = [
        "Α": "A", "Β": "B", "Ε": "E", "Ζ": "Z", "Η": "H", "Ι": "I", "Κ": "K", "Μ": "M", "Ν": "N", "Ο": "O", "Ρ": "P", "Τ": "T", "Χ": "X", "ο": "o"
    ]

    private static func mathCharacters(_ text: String) -> String {
        text.map { character in
            if let command = greek[character] { return "\\" + command + " " }
            if let roman = greekRoman[character] { return "\\mathrm{" + roman + "}" }
            switch character {
            case "#", "$", "%", "&", "_": return "\\" + String(character)
            case "\\": return "\\backslash{}"
            case "{": return " \\{ "
            case "}": return " \\} "
            case "°": return "{}^{\\circ}"
            case "²": return "^{2}"
            case "³": return "^{3}"
            case "∞": return "\\infty "
            case "−": return "-"
            case "×", "·": return "\\cdot "
            case "≤": return "\\leq "
            case "≥": return "\\geq "
            case "≠": return "\\neq "
            case "±": return "\\pm "
            case "→": return "\\to "
            case "~": return "\\sim "
            default:
                return character.unicodeScalars.allSatisfy({ $0.isASCII }) ? String(character) : "\\text{" + escapeText(String(character)) + "}"
            }
        }.joined()
    }

    private struct Piece {
        var text: String
        var fractionOperand: String?
        var operation: String?
        var isSpace = false
        var isFraction = false
        var isPower = false
    }

    private struct Renderer {
        let variables: Set<String>
        let functions: Set<String>
        var inComment = false

        mutating func render(_ source: String, depth: Int = 0) -> String {
            // A pathological export cannot consume the application's call stack.
            guard depth < 128 else { return "\\text{" + escapeText(source) + "}" }
            let chars = Array(source)
            var pieces: [Piece] = []
            var index = 0
            while index < chars.count {
                let character = chars[index]
                let pair = index + 1 < chars.count ? String(chars[index...index + 1]) : ""
                if inComment || pair == "/*" || pair == "//" {
                    let start = index
                    if pair == "//", !inComment { index = chars.count }
                    else {
                        if !inComment { inComment = true; index += 2 }
                        while index < chars.count {
                            if index + 1 < chars.count, chars[index] == "*", chars[index + 1] == "/" {
                                index += 2; inComment = false; break
                            }
                            index += 1
                        }
                    }
                    pieces.append(Piece(text: "\\text{" + escapeText(String(chars[start..<index])) + "}", operation: "comment"))
                    continue
                }
                if character == "\"" || character == "'" {
                    let start = index
                    index += 1
                    while index < chars.count {
                        if chars[index] == "\\", index + 1 < chars.count { index += 2; continue }
                        if chars[index] == character { index += 1; break }
                        index += 1
                    }
                    pieces.append(Piece(text: "\\text{" + escapeText(String(chars[start..<index])) + "}")); continue
                }
                if character == "(" || character == "[" || character == "{" {
                    let close: Character = character == "(" ? ")" : character == "[" ? "]" : "}"
                    if let end = matching(chars, start: index, close: close) {
                        let inner = render(String(chars[(index + 1)..<end]), depth: depth + 1)
                        let openText = mathCharacters(String(character)), closeText = mathCharacters(String(close))
                        pieces.append(Piece(text: openText + inner + closeText,
                                            fractionOperand: character == "(" ? inner : nil))
                        index = end + 1; continue
                    }
                }
                if character.isLetter || character == "_" {
                    let start = index
                    index += 1
                    while index < chars.count && (chars[index].isLetter || chars[index].isNumber || chars[index] == "_") { index += 1 }
                    let prefix = String(chars[start..<index]).lowercased()
                    if prefix.hasPrefix("root"), prefix.dropFirst(4).allSatisfy({ $0.isNumber }),
                       index + 1 < chars.count, chars[index] == "." || chars[index] == ",", chars[index + 1].isNumber {
                        index += 1
                        while index < chars.count && chars[index].isNumber { index += 1 }
                    }
                    let name = String(chars[start..<index])
                    var opening = index
                    while opening < chars.count && chars[opening].isWhitespace { opening += 1 }
                    let lower = name.lowercased()
                    let rootDegree = lower.hasPrefix("root") ? String(name.dropFirst(4)) : ""
                    let isRoot = !rootDegree.isEmpty && rootDegree.allSatisfy { $0.isNumber || $0 == "." || $0 == "," }
                    if opening < chars.count, chars[opening] == "(", let end = matching(chars, start: opening, close: ")"),
                       lower == "sqrt" || lower == "sqr" || isRoot {
                        let argument = render(String(chars[(opening + 1)..<end]), depth: depth + 1)
                        pieces.append(Piece(text: "\\sqrt" + (isRoot ? "[" + rootDegree + "]" : "") + "{" + argument + "}"))
                        index = end + 1; continue
                    }
                    // Documented short notation, without substring replacement
                    // in identifiers such as sinus, sqrVelocity or known sqr2.
                    if !variables.contains(name), !functions.contains(name),
                       let short = shortNumericFunction(chars, start: start, name: name, depth: depth) {
                        pieces.append(Piece(text: short.text)); index = short.end; continue
                    }
                    if functions.contains(name), opening < chars.count, chars[opening] == "(",
                       let end = matching(chars, start: opening, close: ")") {
                        let argument = render(String(chars[(opening + 1)..<end]), depth: depth + 1)
                        pieces.append(Piece(text: "\\operatorname{" + mathCharacters(name) + "}" + String(chars[index..<opening]) + "(" + argument + ")"))
                        index = end + 1
                    } else if variables.contains(name), name.count > 1 {
                        pieces.append(Piece(text: mathCharacters(String(name.prefix(1))) + "_{" + mathCharacters(String(name.dropFirst())) + "}"))
                    } else { pieces.append(Piece(text: mathCharacters(name))) }
                    continue
                }
                if character.isNumber {
                    let start = index
                    index += 1
                    while index < chars.count && (chars[index].isNumber || chars[index] == "." || chars[index] == ",") { index += 1 }
                    let mantissaEnd = index
                    if index < chars.count, chars[index] == "e" || chars[index] == "E" {
                        var exponentEnd = index + 1
                        if exponentEnd < chars.count, chars[exponentEnd] == "+" || chars[exponentEnd] == "-" { exponentEnd += 1 }
                        let exponentStart = exponentEnd
                        while exponentEnd < chars.count && chars[exponentEnd].isNumber { exponentEnd += 1 }
                        if exponentEnd > exponentStart {
                            let mantissa = mathCharacters(String(chars[start..<mantissaEnd]))
                            let exponent = String(chars[(index + 1)..<exponentEnd])
                            pieces.append(Piece(text: mantissa + "\\cdot 10^{" + exponent + "}")); index = exponentEnd; continue
                        }
                    }
                    pieces.append(Piece(text: mathCharacters(String(chars[start..<index])))); continue
                }
                if character.isWhitespace {
                    pieces.append(Piece(text: String(character), isSpace: true))
                } else {
                    pieces.append(Piece(text: mathCharacters(String(character)), operation: "+-=;,* /<>|&:^".contains(character) ? String(character) : nil))
                }
                index += 1
            }
            // A multi-character exponent must be one TeX group, not just its
            // first digit. Parenthesized powers use their existing content.
            var power = 0
            while power < pieces.count {
                if pieces[power].operation == "^" {
                    var next = power + 1
                    while next < pieces.count && pieces[next].isSpace { next += 1 }
                    var sign = ""
                    if next < pieces.count, pieces[next].operation == "-" || pieces[next].operation == "+" {
                        sign = pieces[next].text; next += 1
                        while next < pieces.count && pieces[next].isSpace { next += 1 }
                    }
                    var base = power - 1
                    while base >= 0 && pieces[base].isSpace { base -= 1 }
                    if next < pieces.count, pieces[next].operation == nil, base >= 0, pieces[base].operation == nil {
                        let content = pieces[next].fractionOperand ?? pieces[next].text
                        let baseText = pieces[base].isPower ? "{" + pieces[base].text + "}" : pieces[base].text
                        pieces.replaceSubrange(base...next, with: [Piece(text: baseText + "^{" + sign + content + "}", isPower: true)])
                        power = base + 1
                        continue
                    } else {
                        pieces[power] = Piece(text: "\\text{\\textasciicircum{}}")
                    }
                }
                power += 1
            }
            // Retain the original \over notation, but scope chained and mixed
            // fractions so a/b/c and a/b+c still mean the entered expression.
            var slash = 0
            while slash < pieces.count {
                guard pieces[slash].operation == "/" else { slash += 1; continue }
                var left = slash - 1, right = slash + 1
                while left >= 0 && pieces[left].isSpace { left -= 1 }
                while right < pieces.count && pieces[right].isSpace { right += 1 }
                guard left >= 0, right < pieces.count, pieces[left].operation == nil, pieces[right].operation == nil else {
                    slash += 1; continue
                }
                while left > 0 && pieces[left - 1].operation == nil { left -= 1 }
                while right + 1 < pieces.count && pieces[right + 1].operation == nil { right += 1 }
                while pieces[left].isSpace { left += 1 }
                while pieces[right].isSpace { right -= 1 }
                func operand(_ range: ClosedRange<Int>) -> String {
                    let sequence = Array(pieces[range]).filter { !$0.isSpace }
                    if sequence.count == 1, let group = sequence[0].fractionOperand { return "{" + group + "}" }
                    return pieces[range].map { $0.isFraction ? "{" + $0.text + "}" : $0.text }.joined().trimmingCharacters(in: .whitespaces)
                }
                let fraction = operand(left...(slash - 1)) + " \\over " + operand((slash + 1)...right)
                pieces.replaceSubrange(left...right, with: [Piece(text: fraction, isFraction: true)])
                slash = left + 1
            }
            let substantiveCount = pieces.filter { !$0.isSpace }.count
            return pieces.map { $0.isFraction && substantiveCount > 1 ? "{" + $0.text + "}" : $0.text }.joined()
        }

        private mutating func shortNumericFunction(_ chars: [Character], start: Int, name: String,
                                                   depth: Int) -> (text: String, end: Int)? {
            for function in ["sqrt", "sqr", "sin"] where name.lowercased().hasPrefix(function) {
                guard name.count > function.count else { continue }
                let argumentStart = start + function.count
                let remaining = String(chars[argumentStart...])
                guard let range = remaining.range(of: #"^[0-9]+(?:[.,][0-9]+)?(?:[eE][+-]?[0-9]+)?"#, options: .regularExpression) else { continue }
                let argument = String(remaining[range])
                let end = argumentStart + argument.count
                if end < chars.count, chars[end].isLetter || chars[end] == "_" { continue }
                let formatted = render(argument, depth: depth + 1)
                let code = function == "sin" ? "\\operatorname{sin}(" + formatted + ")" : "\\sqrt{" + formatted + "}"
                return (code, end)
            }
            return nil
        }

        private func matching(_ chars: [Character], start: Int, close: Character) -> Int? {
            let open = chars[start]
            var nesting = 1
            var quote: Character?
            var index = start + 1
            while index < chars.count {
                if let current = quote {
                    if chars[index] == "\\" { index += 2; continue }
                    if chars[index] == current { quote = nil }
                } else if chars[index] == "\"" || chars[index] == "'" { quote = chars[index] }
                else if chars[index] == open { nesting += 1 }
                else if chars[index] == close { nesting -= 1; if nesting == 0 { return index } }
                index += 1
            }
            return nil
        }
    }
}
