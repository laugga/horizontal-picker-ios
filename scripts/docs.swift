// From laugga/ops-templates: change it there.
import Foundation

let docLimits: [(prefix: String, lines: Int)] = [("CLAUDE.md", 5), ("AGENTS.md", 80), ("README.md", 80), ("docs/", 200)]
let skipDirs: Set<String> = [".git", "build", "dist", "node_modules", ".astro", ".build"]
let pathLike = "^[A-Za-z0-9_.@-]+(/[A-Za-z0-9_.@\\-\\[\\]]*)*$"
let extensions = [".md", ".ts", ".js", ".mjs", ".cjs", ".json", ".yml", ".yaml", ".swift", ".py", ".sh", ".astro",
    ".plist", ".xcconfig", ".mk", ".html", ".css", ".xctestplan"]

struct Git {
    var output: String
    var status: Int32
}

func git(_ args: [String]) -> Git {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
    process.arguments = ["git"] + args
    let output = Pipe()
    process.standardOutput = output
    process.standardError = FileHandle.nullDevice
    process.standardInput = FileHandle.nullDevice
    do { try process.run() } catch { return Git(output: "", status: 127) }
    let data = output.fileHandleForReading.readDataToEndOfFile()
    process.waitUntilExit()
    return Git(output: String(decoding: data, as: UTF8.self), status: process.terminationStatus)
}

func matches(_ pattern: String, in text: String) -> [[String]] {
    guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
    return regex.matches(in: text, range: NSRange(text.startIndex..., in: text)).map { match in
        (0..<match.numberOfRanges).map { index in
            Range(match.range(at: index), in: text).map { String(text[$0]) } ?? ""
        }
    }
}

func matchesAll(_ pattern: String, _ text: String) -> Bool { !matches(pattern, in: text).isEmpty }

func dirname(_ path: String) -> String {
    guard let slash = path.lastIndex(of: "/") else { return "" }
    return String(path[..<slash])
}

func basename(_ path: String) -> String {
    path.split(separator: "/", omittingEmptySubsequences: false).last.map(String.init) ?? path
}

// As Node's path.normalize: a trailing slash is kept.
func normalize(_ path: String) -> String {
    if path.isEmpty { return "." }
    let absolute = path.hasPrefix("/")
    let trailing = path.hasSuffix("/")
    var parts: [String] = []
    for part in path.split(separator: "/") {
        if part == "." { continue }
        if part == "..", let last = parts.last, last != ".." {
            parts.removeLast()
        } else if part == "..", absolute {
            continue
        } else {
            parts.append(String(part))
        }
    }
    var result = parts.joined(separator: "/")
    if result.isEmpty && !absolute { result = "." }
    if trailing && !result.isEmpty && result != "." { result += "/" }
    return (absolute ? "/" : "") + result
}

func join(_ head: String, _ tail: String) -> String {
    head.isEmpty ? normalize(tail) : normalize("\(head)/\(tail)")
}

func normpath(_ path: String) -> String {
    let result = normalize(path)
    return result.count > 1 && result.hasSuffix("/") ? String(result.dropLast()) : result
}

func exists(_ path: String) -> Bool { FileManager.default.fileExists(atPath: path) }

func lessThan(_ a: String, _ b: String) -> Bool { a.utf8.lexicographicallyPrecedes(b.utf8) }

// For a directory that is not a git repository yet.
func onDisk(_ root: String = "") -> [String] {
    var files: [String] = []
    let here = root.isEmpty ? "." : root
    for name in (try? FileManager.default.contentsOfDirectory(atPath: here)) ?? [] {
        let path = root.isEmpty ? name : "\(root)/\(name)"
        var isDirectory: ObjCBool = false
        FileManager.default.fileExists(atPath: path, isDirectory: &isDirectory)
        if isDirectory.boolValue {
            if !skipDirs.contains(name) { files += onDisk(path) }
        } else {
            files.append(path)
        }
    }
    return files
}

func tracked() -> (files: Set<String>, dirs: Set<String>, basenames: Set<String>) {
    var files = git(["ls-files", "--cached", "--others", "--exclude-standard"]).output
        .split(whereSeparator: { $0.isWhitespace }).map(String.init)
        .filter(exists) // A file deleted but not staged is still in git's list.
    if files.isEmpty { files = onDisk() }
    var dirs = Set<String>()
    for file in files {
        var dir = dirname(file)
        while !dir.isEmpty {
            dirs.insert("\(dir)/")
            dir = dirname(dir)
        }
    }
    return (Set(files), dirs, Set(files.map(basename)))
}

func ignored(_ path: String) -> Bool {
    git(["check-ignore", "-q", "--no-index", path]).status == 0
}

func targets(_ makefiles: [String]) -> Set<String> {
    var names = Set<String>()
    for makefile in makefiles {
        let text = (try? String(contentsOfFile: makefile, encoding: .utf8)) ?? ""
        for line in text.components(separatedBy: "\n") {
            if let match = matches("^([a-z][a-z-]*):", in: line).first { names.insert(match[1]) }
        }
    }
    return names
}

func docs(_ makefiles: [String]) -> Int32 {
    let (files, dirs, basenames) = tracked()
    let makeTargets = targets(makefiles)
    let tops = Set(files.map { $0.components(separatedBy: "/")[0] })
    var problems: [String] = []
    let markdown = files.filter { $0.hasSuffix(".md") && !$0.hasPrefix("tests/") && !$0.hasPrefix("Tests/") }.sorted(by: lessThan)
    for doc in markdown {
        guard let data = FileManager.default.contents(atPath: doc) else { continue }
        let text = String(decoding: data, as: UTF8.self)
        let lines = text.components(separatedBy: "\n").count - 1
        let limit = docLimits.first { doc == $0.prefix || ($0.prefix.hasSuffix("/") && doc.hasPrefix($0.prefix)) }?.lines
        if let limit, lines > limit { problems.append("\(doc): \(lines) lines, over its \(limit)") }
        let here = doc.contains("/") ? dirname(doc) : ""
        for match in matches("\\]\\(([^)\\s]+)\\)", in: text) {
            let link = match[1]
            if link.hasPrefix("http:") || link.hasPrefix("https:") || link.hasPrefix("mailto:") || link.hasPrefix("#") { continue }
            let path = normpath(join(here, link.components(separatedBy: "#")[0]))
            if !files.contains(path) && !dirs.contains("\(path)/") && !exists(path) {
                problems.append("\(doc): links to \(link), which does not exist")
            }
        }
        for match in matches("`([^`\\n]+)`", in: text) {
            let span = match[1]
            if let target = matches("^make ([a-z][a-z-]*)", in: span).first?[1], !makeTargets.contains(target) {
                problems.append("\(doc): names `make \(target)`, which the Makefile does not have")
            }
            var token = span
            if let line = matches(":\\d+$", in: span).first?[0] { token = String(span.dropLast(line.count)) }
            if !matchesAll(pathLike, token) || !(token.contains("/") || extensions.contains(where: { token.hasSuffix($0) })) { continue }
            let first = token.components(separatedBy: "/")[0]
            var bare = token
            while bare.hasSuffix("/") { bare.removeLast() }
            if bare.contains("/") && !tops.contains(first) && !exists(join(here, first)) { continue } // not a path here, such as `application/json`
            var found: Bool
            if !bare.contains("/") {
                found = basenames.contains { $0.hasSuffix(token) } || dirs.contains(token) || exists(token)
            } else {
                let joined = normpath(join(here, token)) + (token.hasSuffix("/") ? "/" : "")
                found = [token, joined].contains { files.contains($0) || dirs.contains($0) || exists($0) }
            }
            if !found && !ignored(token) { problems.append("\(doc): names `\(span)`, which does not exist") }
        }
    }
    for problem in problems { print("error: \(problem)") }
    print("docs: \(problems.isEmpty ? "ok" : "\(problems.count) problems")")
    return problems.isEmpty ? 0 : 1
}

let args = Array(CommandLine.arguments.dropFirst())
guard args.first == "check", args.count > 1 else {
    print("usage: docs check <makefile>...")
    exit(2)
}
exit(docs(Array(args.dropFirst())))
