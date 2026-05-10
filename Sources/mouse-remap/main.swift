import ApplicationServices
import AppKit
import CoreFoundation
import Foundation

private struct LinearMouseConfig: Decodable {
    let schemes: [Scheme]

    struct Scheme: Decodable {
        let buttons: Buttons?
    }

    struct Buttons: Decodable {
        let mappings: [Mapping]
    }

    struct Mapping: Decodable {
        let button: Int
        let action: String
        let command: Bool?
        let option: Bool?
        let control: Bool?
        let shift: Bool?
    }
}

private enum RemapAction: String {
    case missionControl
}

private struct ButtonMapping {
    let button: Int64
    let action: RemapAction
}

private final class Remapper {
    private let mappingsByButton: [Int64: ButtonMapping]
    private let logEvents: Bool
    private var tap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?

    init(mappings: [ButtonMapping], logEvents: Bool) {
        var mappingsByButton: [Int64: ButtonMapping] = [:]
        for mapping in mappings {
            mappingsByButton[mapping.button] = mapping
        }

        self.mappingsByButton = mappingsByButton
        self.logEvents = logEvents
    }

    func run() throws {
        guard AXIsProcessTrusted() else {
            throw RuntimeError("""
            Accessibility permission is required.
            Open System Settings > Privacy & Security > Accessibility and allow this binary, then run it again.
            """)
        }

        let mask = (1 << CGEventType.otherMouseDown.rawValue)
            | (1 << CGEventType.otherMouseUp.rawValue)
            | (1 << CGEventType.tapDisabledByTimeout.rawValue)
            | (1 << CGEventType.tapDisabledByUserInput.rawValue)

        let callback: CGEventTapCallBack = { proxy, type, event, userInfo in
            guard let userInfo else {
                return Unmanaged.passUnretained(event)
            }

            let remapper = Unmanaged<Remapper>.fromOpaque(userInfo).takeUnretainedValue()
            return remapper.handle(proxy: proxy, type: type, event: event)
        }

        let userInfo = Unmanaged.passUnretained(self).toOpaque()
        tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: CGEventMask(mask),
            callback: callback,
            userInfo: userInfo
        )

        guard let tap else {
            throw RuntimeError("Could not create the event tap. Check Accessibility/Input Monitoring permissions.")
        }

        runLoopSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        guard let runLoopSource else {
            throw RuntimeError("Could not create the event tap run loop source.")
        }

        CFRunLoopAddSource(CFRunLoopGetCurrent(), runLoopSource, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        CFRunLoopRun()
    }

    private func handle(proxy: CGEventTapProxy, type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap {
                CGEvent.tapEnable(tap: tap, enable: true)
            }
            return Unmanaged.passUnretained(event)
        }

        let button = event.getIntegerValueField(.mouseEventButtonNumber)
        if logEvents, type == .otherMouseDown {
            print("otherMouseDown button=\(button)")
            fflush(stdout)
        }

        guard let mapping = mappingsByButton[button] else {
            return Unmanaged.passUnretained(event)
        }

        if type == .otherMouseDown {
            perform(mapping.action)
        }

        // Suppress both down and up for mapped buttons so the original click does not leak through.
        return nil
    }

    private func perform(_ action: RemapAction) {
        switch action {
        case .missionControl:
            openMissionControl()
        }
    }

    private func openMissionControl() {
        let url = URL(fileURLWithPath: "/System/Applications/Mission Control.app")
        let configuration = NSWorkspace.OpenConfiguration()
        NSWorkspace.shared.openApplication(at: url, configuration: configuration) { _, error in
            if let error {
                fputs("mouse-remap: could not open Mission Control: \(error)\n", stderr)
            }
        }
    }
}

private struct RuntimeError: Error, CustomStringConvertible {
    let description: String

    init(_ description: String) {
        self.description = description
    }
}

private func loadMappings(from path: String) throws -> [ButtonMapping] {
    let data = try Data(contentsOf: URL(fileURLWithPath: expandedPath(path)))
    let config = try JSONDecoder().decode(LinearMouseConfig.self, from: data)
    var mappings: [ButtonMapping] = []
    var seen = Set<String>()

    for scheme in config.schemes {
        for mapping in scheme.buttons?.mappings ?? [] {
            guard let action = RemapAction(rawValue: mapping.action) else {
                continue
            }

            let key = "\(mapping.button):\(mapping.action)"
            if seen.insert(key).inserted {
                mappings.append(ButtonMapping(button: Int64(mapping.button), action: action))
            }
        }
    }

    return mappings
}

private func expandedPath(_ path: String) -> String {
    if path == "~" {
        return FileManager.default.homeDirectoryForCurrentUser.path
    }

    if path.hasPrefix("~/") {
        return FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(String(path.dropFirst(2)))
            .path
    }

    return path
}

private func argument(after flag: String) -> String? {
    guard let index = CommandLine.arguments.firstIndex(of: flag) else {
        return nil
    }

    let next = CommandLine.arguments.index(after: index)
    guard next < CommandLine.arguments.endIndex else {
        return nil
    }

    return CommandLine.arguments[next]
}

private let configPath = argument(after: "--config") ?? "~/.config/mouse-remap/linearmouse.json"
private let logEvents = CommandLine.arguments.contains("--log-events")

do {
    let mappings = try loadMappings(from: configPath)
    guard !mappings.isEmpty else {
        throw RuntimeError("No supported mappings found in \(configPath).")
    }

    if CommandLine.arguments.contains("--check-config") {
        print("Loaded \(mappings.count) supported mapping(s) from \(expandedPath(configPath)).")
        for mapping in mappings {
            print("button \(mapping.button) -> \(mapping.action.rawValue)")
        }
        exit(0)
    }

    print("mouse-remap running with \(mappings.count) mapping(s) from \(expandedPath(configPath)).")
    try Remapper(mappings: mappings, logEvents: logEvents).run()
} catch {
    fputs("mouse-remap: \(error)\n", stderr)
    exit(1)
}
