#!/usr/bin/env swift
// The corrections check.sh fix makes that neither swift format nor SwiftLint can.
//
//   swift fix.swift chains FILE...           every .call() of a chain of two or more on its own line
//   swift fix.swift chains --check FILE...   change nothing: print where that is not so
//   swift fix.swift join FILE...             after swift format: `label: base` back on one line above its chain
//   swift fix.swift defaults FINDINGS        add `= .empty` where ComposeLint reported ModifierWithoutDefault
//
// `chains` only adds line breaks before a `.`; swift format, run after it, sets the indentation. A call is `.name(...)` or
// `.name { }` with a lowercase name: property paths, units and types are not. Strings and comments are never touched.
import Foundation

struct Token {
    enum Kind { case word, literal, punct }
    let kind: Kind
    let text: String
    let start: Int
    let spaceBefore: Bool
    let newlineBefore: Bool
}

struct Unreadable: Error {}

func tokenize(_ c: [Character]) throws -> [Token] {
    var out: [Token] = []
    var i = 0
    var space = false
    var newline = false
    func at(_ j: Int) -> Character { j < c.count ? c[j] : "\0" }

    // The end of the string literal whose `#`s or quote start at `j`.
    func string(_ j: Int) throws -> Int {
        var k = j
        var hashes = 0
        while at(k) == "#" { hashes += 1; k += 1 }
        let quotes = at(k + 1) == "\"" && at(k + 2) == "\"" ? 3 : 1
        k += quotes
        func closes(_ m: Int) -> Bool {
            (0..<quotes).allSatisfy { at(m + $0) == "\"" } && (0..<hashes).allSatisfy { at(m + quotes + $0) == "#" }
        }
        while k < c.count {
            if closes(k) { return k + quotes + hashes }
            if c[k] == "\\", (0..<hashes).allSatisfy({ at(k + 1 + $0) == "#" }) {
                k += 1 + hashes
                if at(k) != "(" { k += 1; continue }
                var depth = 0
                while k < c.count {
                    if c[k] == "\"" || c[k] == "#" && at(k + 1) == "\"" { k = try string(k); continue }
                    if c[k] == "(" { depth += 1 }
                    if c[k] == ")" { depth -= 1; if depth == 0 { break } }
                    k += 1
                }
            }
            if quotes == 1 && at(k) == "\n" { break }
            k += 1
        }
        throw Unreadable()
    }

    let operators = Set("=-+*/%<>!&|^~?")
    while i < c.count {
        let ch = c[i]
        if ch.isWhitespace {
            space = true
            if ch.isNewline { newline = true }
            i += 1
            continue
        }
        if ch == "/" && at(i + 1) == "/" {
            while i < c.count && !c[i].isNewline { i += 1 }
            space = true
            continue
        }
        if ch == "/" && at(i + 1) == "*" {
            var depth = 0
            repeat {
                if at(i) == "/" && at(i + 1) == "*" { depth += 1; i += 2 } else if at(i) == "*" && at(i + 1) == "/" { depth -= 1; i += 2 } else {
                    if at(i).isNewline { newline = true }
                    i += 1
                }
            } while depth > 0 && i < c.count
            space = true
            continue
        }
        var j = i
        var kind = Token.Kind.punct
        var hash = i
        while at(hash) == "#" { hash += 1 }
        if at(hash) == "\"" {
            j = try string(i)
            kind = .literal
        } else if hash > i && at(hash) == "/" {
            j = hash + 1
            while j < c.count && !(c[j] == "/" && at(j + 1) == "#") { j += 1 }
            j += 1 + (hash - i)
            kind = .literal
        } else if ch.isNumber {
            while at(j).isNumber || at(j).isLetter || at(j) == "_" || at(j) == "." && at(j + 1).isNumber { j += 1 }
            kind = .literal
        } else if ch.isLetter || ch == "_" || ch == "$" || ch == "`" || ch == "#" {
            j += 1
            while at(j).isLetter || at(j).isNumber || at(j) == "_" || at(j) == "`" { j += 1 }
            kind = .word
        } else if ch == "." && at(i + 1) == "." {
            while at(j) == "." || at(j) == "<" { j += 1 }
        } else if operators.contains(ch) {
            // `?` and `!` stand alone, so that `?.` and `!(` read as what they are.
            j += 1
            if !"?!".contains(ch) || at(j) == "=" || at(j) == "?" {
                while operators.contains(at(j)) && !(at(j) == "/" && (at(j + 1) == "/" || at(j + 1) == "*")) { j += 1 }
            }
        } else {
            j += 1
        }
        j = min(j, c.count)
        out.append(Token(kind: kind, text: String(c[i..<j]), start: i, spaceBefore: space, newlineBefore: newline))
        space = false
        newline = false
        i = j
    }
    return out
}

let keywords: Set<String> = [
    "as", "associatedtype", "await", "break", "case", "catch", "class", "continue", "default", "defer", "deinit", "do", "else",
    "enum", "extension", "fallthrough", "for", "func", "guard", "if", "import", "in", "init", "inout", "is", "let", "operator",
    "protocol", "repeat", "return", "some", "any", "static", "struct", "subscript", "switch", "throw", "throws", "try",
    "typealias", "var", "where", "while", "#if", "#elseif", "#else", "#endif",
]

/// The offsets at which a line break is missing.
func missingBreaks(_ t: [Token]) -> [Int] {
    var closeOf: [Int: Int] = [:]
    var open: [Int] = []
    // A `{` that is the body of an `if`, `guard`, `while`, `switch` or `for`: Swift allows no trailing closure there.
    var bodies: Set<Int> = []
    var conditions: [Int] = []  // bracket depths with a condition still open
    for (i, token) in t.enumerated() {
        switch token.text {
        case "(", "[", "{":
            if token.text == "{" && conditions.last == open.count {
                bodies.insert(i)
                conditions.removeLast()
            }
            open.append(i)
        case ")", "]", "}":
            if let o = open.popLast() { closeOf[o] = i }
            while let d = conditions.last, d > open.count { conditions.removeLast() }
        case "if", "guard", "while", "switch", "for":
            let label = i + 1 < t.count && t[i + 1].text == ":"
            if !label && (i == 0 || t[i - 1].text != ".") { conditions.append(open.count) }
        default: break
        }
    }

    var used: Set<Int> = []  // tokens that already belong to an expression read from further left
    var out: [Int] = []
    func text(_ i: Int) -> String { i < t.count ? t[i].text : "" }
    func isExpressionEnd(_ i: Int) -> Bool {
        guard i >= 0 else { return false }
        let p = t[i]
        if p.kind == .literal { return true }
        if p.kind == .word { return !keywords.contains(p.text) }
        return [")", "]", "}"].contains(p.text) || (p.text == "?" || p.text == "!") && !p.spaceBefore
    }
    // Past `<...>` of a generic argument list that starts at `i`, or `i` when that is no such list.
    func generics(_ i: Int) -> Int {
        guard text(i) == "<", !t[i].spaceBefore else { return i }
        var depth = 0
        var j = i
        while j < t.count {
            let s = t[j].text
            if s.allSatisfy({ $0 == "<" }) { depth += s.count } else if s.first == ">" {
                depth -= s.prefix { $0 == ">" }.count
                if depth <= 0 { return [".", "("].contains(text(j + 1)) ? j + 1 : i }
            } else if !(t[j].kind == .word || [",", ".", "?", "[", "]", ":", "&"].contains(s)) {
                return i
            }
            j += 1
        }
        return i
    }
    // Past the arguments, subscripts and trailing closures that start at `i`; `called` when there are arguments or a closure.
    func suffixes(_ i: inout Int) -> Bool {
        var called = false
        var closure = false
        i = generics(i)
        while i < t.count {
            let s = t[i].text
            if !t[i].newlineBefore && (s == "(" || s == "[") && !(s == "[" && t[i].spaceBefore) {
                if s == "(" { called = true }
            } else if !t[i].newlineBefore && s == "{" && !bodies.contains(i) {
                called = true
                closure = true
            } else if closure && t[i].kind == .word && text(i + 1) == ":" && text(i + 2) == "{" {
                i += 2
                continue
            } else if !t[i].spaceBefore && (s == "!" || s == "?" && (text(i + 1) == "." || text(i + 1) == "(")) {
                i += 1
                continue
            } else {
                break
            }
            guard let end = closeOf[i] else { break }
            used.insert(i)
            i = end + 1
        }
        return called
    }

    for start in t.indices where !used.contains(start) {
        var i = start
        let token = t[start]
        if token.text == "." && !isExpressionEnd(start - 1) {
            // `.name(...)` with nothing before it is the base of its chain.
            if start > 0 && t[start - 1].text == "\\" { continue }
            i += 1
            guard i < t.count, t[i].kind != .punct else { continue }
            used.insert(i)
            i += 1
        } else if token.text == "(" || token.text == "[" {
            guard let end = closeOf[start] else { continue }
            i = end + 1
        } else if token.kind == .literal || token.kind == .word && !keywords.contains(token.text) {
            if start > 0 && (t[start - 1].text == "." || t[start - 1].text == "\\") { continue }
            i += 1
        } else {
            continue
        }
        _ = suffixes(&i)
        var calls: [Int] = []  // the token each `.call` starts at
        while i < t.count, t[i].text == "." || t[i].text == "?" && text(i + 1) == "." {
            let dot = t[i].text == "?" ? i + 1 : i
            let name = dot + 1
            guard name < t.count, t[name].kind != .punct else { break }
            let first = i
            used.insert(name)
            i = name + 1
            if suffixes(&i) && t[name].text.first?.isUppercase != true { calls.append(first) }
        }
        if calls.count >= 2 {
            out += calls.filter { !t[$0].newlineBefore }.map { t[$0].start }
        }
    }
    return out.sorted()
}

func chains(_ files: [String], check: Bool) {
    var findings = 0
    for file in files {
        guard let source = try? String(contentsOfFile: file, encoding: .utf8) else { continue }
        // CRLF would be one character, and a file that has it is left as it is.
        var c = Array(source)
        guard let tokens = try? tokenize(c) else {
            FileHandle.standardError.write("fix.swift: not read, left as it is: \(file)\n".data(using: .utf8)!)
            continue
        }
        let breaks = missingBreaks(tokens)
        if check {
            var line = 1
            var from = 0
            for b in breaks {
                line += c[from..<b].filter(\.isNewline).count
                from = b
                print("\(file):\(line): warning: [ChainStyle] a chain of calls has each .call() on its own line")
            }
            findings += breaks.count
            continue
        }
        guard !breaks.isEmpty else { continue }
        for b in breaks.reversed() {
            var lineStart = b
            while lineStart > 0 && !c[lineStart - 1].isNewline { lineStart -= 1 }
            var indent = 0
            while lineStart + indent < b && c[lineStart + indent] == " " { indent += 1 }
            var from = b
            while from > lineStart && c[from - 1] == " " { from -= 1 }
            c.replaceSubrange(from..<b, with: Array("\n" + String(repeating: " ", count: indent + 4)))
        }
        try? String(c).write(toFile: file, atomically: false, encoding: .utf8)
    }
    if check { FileHandle.standardError.write("\(findings)\n".data(using: .utf8)!) }
}

/// swift format puts the base of a chain on the line after its `label:` or `=`; ours keeps it on the first line. The chain's
/// lines are already indented to match, as swift format gives them the indent of the base it moved down.
func join(_ files: [String]) {
    for file in files {
        guard let source = try? String(contentsOfFile: file, encoding: .utf8) else { continue }
        var c = Array(source)
        guard let t = try? tokenize(c) else { continue }
        func lineStart(_ offset: Int) -> Int {
            var i = offset
            while i > 0 && !c[i - 1].isNewline { i -= 1 }
            return i
        }
        var cuts: [(Int, Int)] = []
        for i in t.indices where (t[i].text == ":" || t[i].text == "=") && i + 1 < t.count && t[i + 1].newlineBefore {
            var j = i + 2
            var depth = 0
            while j < t.count && !t[j].newlineBefore {
                if "([{".contains(t[j].text) { depth += 1 }
                if ")]}".contains(t[j].text) { depth -= 1 }
                j += 1
            }
            guard depth == 0, j < t.count, t[j].text == "." || t[j].text == "?" else { continue }
            let base = t[i + 1].start
            guard base - lineStart(base) == t[j].start - lineStart(t[j].start) else { continue }
            var after = t[i].start + 1
            while c[after] == " " { after += 1 }
            // Only blank between: a comment there stays where it is.
            guard c[after].isNewline, c[after..<base].allSatisfy(\.isWhitespace) else { continue }
            var end = base
            while end < c.count && !c[end].isNewline { end += 1 }
            guard t[i].start + 2 - lineStart(t[i].start) + (end - base) <= 100 else { continue }
            cuts.append((t[i].start + 1, base))
        }
        guard !cuts.isEmpty else { continue }
        for (from, to) in cuts.reversed() { c.replaceSubrange(from..<to, with: [" "]) }
        try? String(c).write(toFile: file, atomically: false, encoding: .utf8)
    }
}

func defaults(_ findings: String) {
    let pattern = try! NSRegularExpression(pattern: #"\b\w*[mM]odifier\s*:\s*Modifier(?=\s*[,)])"#)
    var lines: [String: [Int]] = [:]
    for line in (try? String(contentsOfFile: findings, encoding: .utf8))?.split(separator: "\n") ?? [] {
        guard line.contains("[ModifierWithoutDefault]") else { continue }
        let parts = line.split(separator: ":")
        if parts.count > 2, let n = Int(parts[1]) { lines[String(parts[0]), default: []].append(n) }
    }
    for (file, numbers) in lines {
        guard var source = try? String(contentsOfFile: file, encoding: .utf8) else { continue }
        // From the last, so that the line numbers of the others still hold.
        for n in numbers.sorted(by: >) {
            var start = source.startIndex
            for _ in 1..<n { start = source[start...].firstIndex(of: "\n").map { source.index(after: $0) } ?? source.endIndex }
            let range = NSRange(start..<source.endIndex, in: source)
            guard let match = pattern.firstMatch(in: source, range: range), let found = Range(match.range, in: source) else { continue }
            source.insert(contentsOf: " = .empty", at: found.upperBound)
        }
        try? source.write(toFile: file, atomically: false, encoding: .utf8)
    }
}

var arguments = Array(CommandLine.arguments.dropFirst())
switch arguments.isEmpty ? "" : arguments.removeFirst() {
case "chains":
    let check = arguments.first == "--check"
    chains(check ? Array(arguments.dropFirst()) : arguments, check: check)
case "join":
    join(arguments)
case "defaults" where arguments.count == 1:
    defaults(arguments[0])
default:
    FileHandle.standardError.write("usage: fix.swift chains [--check] FILE... | join FILE... | defaults FINDINGS\n".data(using: .utf8)!)
    exit(2)
}
