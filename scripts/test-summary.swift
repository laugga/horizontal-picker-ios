// From laugga/ops-templates: change it there.
import Foundation

func firstLine(_ text: String) -> String {
    text.components(separatedBy: "\n").first ?? ""
}

func groups(_ pattern: String, in text: String) -> [[String]] {
    guard let regex = try? NSRegularExpression(pattern: pattern, options: [.dotMatchesLineSeparators]) else { return [] }
    let whole = NSRange(text.startIndex..., in: text)
    return regex.matches(in: text, range: whole).map { match in
        (0..<match.numberOfRanges).map { index in
            Range(match.range(at: index), in: text).map { String(text[$0]) } ?? ""
        }
    }
}

func unescape(_ text: String) -> String {
    var result = text
    for (entity, value) in [("&lt;", "<"), ("&gt;", ">"), ("&quot;", "\""), ("&apos;", "'")] {
        result = result.replacingOccurrences(of: entity, with: value)
    }
    for match in groups("&#(x[0-9A-Fa-f]+|[0-9]+);", in: text) {
        let digits = match[1]
        let code = digits.hasPrefix("x") ? UInt32(digits.dropFirst(), radix: 16) : UInt32(digits)
        if let code, let scalar = Unicode.Scalar(code) {
            result = result.replacingOccurrences(of: match[0], with: String(Character(scalar)))
        }
    }
    return result.replacingOccurrences(of: "&amp;", with: "&")
}

func attributes(_ text: String) -> [String: String] {
    var found: [String: String] = [:]
    for match in groups("([A-Za-z_:][\\w:.-]*)=\"([^\"]*)\"", in: text) { found[match[1]] = unescape(match[2]) }
    return found
}

struct Outcome {
    var passed: Int
    var failures: [String]
}

func xcresult(_ data: Data) throws -> Outcome {
    guard let summary = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { throw CocoaError(.fileReadCorruptFile) }
    let passed = summary["passedTests"] as? Int ?? 0
    var failures: [String] = []
    for failure in summary["testFailures"] as? [[String: Any]] ?? [] {
        let name = failure["testName"] as? String ?? ""
        failures.append("\(name): \(firstLine(failure["failureText"] as? String ?? ""))")
    }
    return Outcome(passed: passed, failures: failures)
}

func xunit(_ text: String) -> Outcome {
    var passed = 0
    var failures: [String] = []
    for match in groups("<testcase\\b([^>]*?)(?:/>|>(.*?)</testcase>)", in: text) {
        let test = attributes(match[1])
        let name = "\(test["classname"] ?? "").\(test["name"] ?? "")"
        if let failure = groups("<failure\\b([^>]*?)(?:/>|>)", in: match[2]).first {
            failures.append("\(name): \(firstLine(attributes(failure[1])["message"] ?? ""))")
        } else {
            passed += 1
        }
    }
    return Outcome(passed: passed, failures: failures)
}

let args = Array(CommandLine.arguments.dropFirst())
if args.count != 2 {
    print("usage: test-summary <name> <results-file>")
    exit(2)
}
let name = args[0]
let file = args[1]
var outcome: Outcome
do {
    let data = try Data(contentsOf: URL(fileURLWithPath: file))
    if file.hasSuffix(".xml") {
        outcome = xunit(String(decoding: data, as: UTF8.self))
    } else if file.hasSuffix(".json") {
        outcome = try xcresult(data)
    } else {
        throw CocoaError(.fileReadUnknown)
    }
} catch {
    print("test-summary: cannot read \(file)")
    exit(1)
}

let ran = outcome.passed + outcome.failures.count > 0
print(ran ? "\(name): \(outcome.passed) passed, \(outcome.failures.count) failed" : "\(name): no tests ran")
for failure in outcome.failures { print("  ✘ \(failure)") }
