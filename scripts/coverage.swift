// From laugga/ops-templates: change it there.
import Foundation

let floorFile = ".coverage-floor"

// A dependency's Sources/ is under .build/checkouts/.
func isOwnSource(_ path: String?) -> Bool {
    guard let path else { return false }
    return path.contains("/Sources/") && !path.contains("/.build/")
}

// A file is listed under the library and the test bundle, and only the bundle's copy ran.
func percent(package targets: [[String: Any]]) -> Double? {
    var lines: [String: (covered: Int, count: Int)] = [:]
    for file in targets.flatMap({ $0["files"] as? [[String: Any]] ?? [] }) {
        guard let path = file["path"] as? String, isOwnSource(path) else { continue }
        let covered = (file["coveredLines"] as? NSNumber)?.intValue ?? 0
        let count = (file["executableLines"] as? NSNumber)?.intValue ?? 0
        if covered >= lines[path]?.covered ?? 0 { lines[path] = (covered, count) }
    }
    let count = lines.values.reduce(0) { $0 + $1.count }
    return count == 0 ? nil : Double(lines.values.reduce(0) { $0 + $1.covered }) / Double(count) * 100
}

func percent(_ report: String) -> Double? {
    guard let data = FileManager.default.contents(atPath: report),
        let json = try? JSONSerialization.jsonObject(with: data)
    else {
        print("coverage: cannot read \(report)")
        exit(1)
    }
    if let targets = json as? [[String: Any]] {
        guard let app = targets.first(where: { ($0["name"] as? String)?.hasSuffix(".app") == true }),
            let executable = (app["executableLines"] as? NSNumber)?.intValue, executable > 0,
            let coverage = (app["lineCoverage"] as? NSNumber)?.doubleValue
        else { return nil }
        return coverage * 100
    }
    if let targets = (json as? [String: Any])?["targets"] as? [[String: Any]] { return percent(package: targets) }
    let exported = (json as? [String: Any])?["data"] as? [[String: Any]]
    guard let files = exported?.first?["files"] as? [[String: Any]] else {
        print("coverage: cannot read \(report)")
        exit(1)
    }
    var covered = 0
    var count = 0
    for file in files where isOwnSource(file["filename"] as? String) {
        let lines = (file["summary"] as? [String: Any])?["lines"] as? [String: Any]
        covered += (lines?["covered"] as? NSNumber)?.intValue ?? 0
        count += (lines?["count"] as? NSNumber)?.intValue ?? 0
    }
    return count == 0 ? nil : Double(covered) / Double(count) * 100
}

func check(_ report: String) -> Int32 {
    guard let value = percent(report) else {
        print("coverage: no code to measure yet")
        return 0
    }
    var floor = 0
    if let text = try? String(contentsOfFile: floorFile, encoding: .utf8) {
        floor = Int(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(while: { $0.isNumber })) ?? 0
    }
    if value < Double(floor) {
        print("error: line coverage \(String(format: "%.1f", value))% is below its floor, \(floor)% in \(floorFile)")
        return 1
    }
    let hint = Int(value) > floor ? ", raise it: make coverage-floor-update" : ""
    print("coverage: \(String(format: "%.1f", value))% (floor \(floor)%\(hint))")
    return 0
}

func floorUpdate(_ report: String) -> Int32 {
    guard let value = percent(report) else {
        print("coverage: no code to measure yet")
        return 0
    }
    try? "\(Int(value))\n".write(toFile: floorFile, atomically: true, encoding: .utf8)
    print("coverage: floor set to \(Int(value))%")
    return 0
}

let args = Array(CommandLine.arguments.dropFirst())
guard args.count == 2, args[0] == "check" || args[0] == "floor-update" else {
    print("usage: coverage check|floor-update <report>")
    exit(2)
}
exit(args[0] == "check" ? check(args[1]) : floorUpdate(args[1]))
