// From laugga/ops-templates: change it there.
import Foundation

func git(_ args: [String]) -> String {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
    process.arguments = ["git"] + args
    let output = Pipe()
    process.standardOutput = output
    process.standardError = FileHandle.nullDevice
    process.standardInput = FileHandle.nullDevice
    do { try process.run() } catch { return "" }
    let data = output.fileHandleForReading.readDataToEndOfFile()
    process.waitUntilExit()
    return process.terminationStatus == 0 ? String(decoding: data, as: UTF8.self) : ""
}

func count(_ value: Any) -> Int {
    if let array = value as? [Any] { return array.count }
    if let object = value as? [String: Any] {
        if let fingerprints = object["fingerprints"] as? [String: Any] { return fingerprints.count }
        // JSON true is a number here too, and counts 1, as the sum below would.
        if let number = object["count"] as? NSNumber, number.doubleValue == number.doubleValue.rounded() {
            return number.intValue
        }
        return object.values.reduce(0) { $0 + count($1) }
    }
    return 1
}

func parse(_ text: String, _ file: String) -> Int {
    guard let json = try? JSONSerialization.jsonObject(with: Data(text.utf8), options: [.fragmentsAllowed]) else {
        print("error: \(file) is not JSON")
        exit(1)
    }
    return count(json)
}

func words(_ text: String) -> [String] {
    text.split(whereSeparator: { $0.isWhitespace }).map(String.init)
}

func baselines(_ args: [String]) -> Int32 {
    let split = args.firstIndex(of: "--")
    let files = split.map { Array(args[..<$0]) } ?? args
    let configs = split.map { Array(args[($0 + 1)...]) } ?? []
    let given = ProcessInfo.processInfo.environment["GITHUB_BASE_REF"] ?? ""
    let branch = given.isEmpty ? "dev" : given
    let base = git(["merge-base", "HEAD", "origin/\(branch)"]).trimmingCharacters(in: .whitespacesAndNewlines)
    if base.isEmpty {
        print("baselines: no origin/\(branch) to compare with")
        return 0
    }
    let changed = Set(words(git(["diff", "--name-only", base])))
    var grew: [String] = []
    for file in files {
        let before = git(["show", "\(base):\(file)"])
        let was = before.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0 : parse(before, file)
        var now = 0
        if let text = try? String(contentsOfFile: file, encoding: .utf8) { now = parse(text, file) }
        if now > was { grew.append("\(file): \(was) → \(now)") }
    }
    if !grew.isEmpty && !configs.contains(where: { changed.contains($0) }) {
        for line in grew { print("error: \(line), with no change to \(configs.joined(separator: ", "))") }
        print("baselines: a baseline grows only in the change that adds the rule")
        return 1
    }
    print("baselines: ok")
    return 0
}

let args = Array(CommandLine.arguments.dropFirst())
guard args.first == "check" else {
    print("usage: baselines check <baselines>... -- <configs>...")
    exit(2)
}
exit(baselines(Array(args.dropFirst())))
