// Mac Purr: short, built-in trackpad-only demo.
// MultitouchSupport function signatures and waveform schema follow
// nospeaker by Cody Collier (MIT): https://github.com/os6/nospeaker
import Foundation
import CoreFoundation
import Darwin

typealias List = @convention(c) () -> Unmanaged<CFArray>?
typealias BuiltIn = @convention(c) (UnsafeMutableRawPointer) -> Bool
typealias DeviceID = @convention(c) (UnsafeMutableRawPointer, UnsafeMutablePointer<UInt64>) -> Int32
typealias CreateMotor = @convention(c) (UInt64) -> Unmanaged<CFTypeRef>?
typealias Access = @convention(c) (CFTypeRef) -> Int32
typealias CreatePulse = @convention(c) (CFDictionary, Int32) -> UnsafeMutableRawPointer?
typealias Actuate = @convention(c) (UnsafeMutableRawPointer, UnsafeMutableRawPointer, UInt32, Float, Float) -> Int32
struct DemoError: Error, CustomStringConvertible { let description: String }
let tempo = 27.0
let carrier = 180.0
let pulseMs = 1000.0 * 3 / carrier
func strength(_ i: Int, count: Int) -> Float {
    let t = Double(i) / tempo
    let fade = max(0, min(1, t / 0.20, (Double(count - 1) / tempo - t) / 0.25))
    return Float(0.30 * fade * (0.73 + 0.27 * sin(2 * .pi * t / 1.75)))
}
func referenceRhythm(at t: Double) -> Double {
    return 31 + sin(2 * .pi * t / 2.9 + 0.2)
}
func referenceLevel(at t: Double, duration: Double) -> Float {
    let phase = (t / 1.75).truncatingRemainder(dividingBy: 1)
    let swell = phase < 0.36
        ? 0.43 + 0.35 * sin(.pi * phase / 0.36)
        : 0.43 + 0.57 * sin(.pi * (phase - 0.36) / 0.64)
    let fade = max(0, min(1, t / 0.20, (duration - t) / 0.25))
    return Float(0.30 * fade * swell)
}
func play(probe: Bool, count: Int, reference: Bool) throws {
    guard let handle = dlopen("/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport", RTLD_NOW) else {
        throw DemoError(description: "MultitouchSupport unavailable.")
    }
    func load<T>(_ name: String, _ type: T.Type) throws -> T {
        guard let p = dlsym(handle, name) else { throw DemoError(description: "Missing macOS function: " + name) }
        return unsafeBitCast(p, to: T.self)
    }
    let listFn = try load("MTDeviceCreateList", List.self)
    let internalFn = try load("MTDeviceIsBuiltIn", BuiltIn.self)
    let idFn = try load("MTDeviceGetDeviceID", DeviceID.self)
    let makeMotor = try load("MTActuatorCreateFromDeviceID", CreateMotor.self)
    let openMotor = try load("MTActuatorOpen", Access.self)
    let closeMotor = try load("MTActuatorClose", Access.self)
    let makePulse = try load("MTActuationCreateFromDictionary", CreatePulse.self)
    let actuate = try load("MTActuationActuate", Actuate.self)
    guard let list = listFn()?.takeRetainedValue() else { throw DemoError(description: "No trackpad found.") }
    var motor: CFTypeRef?
    for i in 0..<CFArrayGetCount(list) {
        guard let raw = CFArrayGetValueAtIndex(list, i) else { continue }
        let device = UnsafeMutableRawPointer(mutating: raw)
        var id: UInt64 = 0
        if internalFn(device), idFn(device, &id) == 0,
           let ref = makeMotor(id)?.takeRetainedValue(), openMotor(ref) == 0 {
            motor = ref
            break
        }
    }
    guard let motor else { throw DemoError(description: "Could not open the built-in Force Touch trackpad.") }
    defer { _ = closeMotor(motor) }
    let shape: [String: Any] = [
        "BaseWaveform": ["Type": "Gaussian", "Amplitude": 0.0, "DurationMS": pulseMs],
        "Tones": [["Type": "Sine", "Amplitude": 1.0, "DurationMS": pulseMs, "DelayMS": 0.0, "FrequencykHz": carrier / 1000]],
    ]
    guard let pulse = makePulse(shape as CFDictionary, 0) else { throw DemoError(description: "macOS rejected the waveform.") }
    defer { Unmanaged<AnyObject>.fromOpaque(pulse).release() }
    if probe { print("Built-in actuator opened; 180 Hz pulse created; no vibration sent."); return }
    let pointer = Unmanaged.passUnretained(motor).toOpaque()
    let t0 = ProcessInfo.processInfo.systemUptime
    var sent = 0
    let duration = Double(count) / tempo
    var slots: [Double] = []
    if reference {
        var next = 0.0
        while next < duration {
            slots.append(next)
            next += 1 / referenceRhythm(at: next)
        }
    } else {
        slots = (0..<count).map { Double($0) / tempo }
    }
    for (i, offset) in slots.enumerated() {
        let target = t0 + offset
        let gap = target - ProcessInfo.processInfo.systemUptime
        if gap > 0 { Thread.sleep(forTimeInterval: gap) }
        // Skip late pulses rather than firing a backlog.
        if ProcessInfo.processInfo.systemUptime - target > 0.016 { continue }
        let level = reference ? referenceLevel(at: offset, duration: duration) : strength(i, count: count)
        if level <= 0 { continue }
        let status = actuate(pulse, pointer, 0, level, 0)
        guard status == 0 else { throw DemoError(description: "macOS rejected a pulse (status \(status)); stopped.") }
        sent += 1
    }
    Thread.sleep(forTimeInterval: max(0, t0 + duration - ProcessInfo.processInfo.systemUptime))
    guard sent >= count / 2 else { throw DemoError(description: "Timing was interrupted; try again from Terminal.") }
    print("Purr complete: \(sent) pulses accepted.")
}
let usage = "Usage: mac-purr [--seconds N] [--original] [--dry-run | --probe]\nN: whole seconds, 1–30 (default: 3)."
do {
    var seconds = 3
    var mode = ""
    var durationSet = false
    var reference = true
    var args = CommandLine.arguments.dropFirst().makeIterator()
    while let arg = args.next() {
        switch arg {
        case "--help", "-h":
            print(usage)
            exit(0)
        case "--original":
            reference = false
        case "--seconds":
            guard !durationSet, let value = args.next(), let n = Int(value), (1...30).contains(n) else {
                throw DemoError(description: "--seconds expects one whole number from 1 to 30.\n" + usage)
            }
            seconds = n
            durationSet = true
        case "--probe", "--dry-run":
            guard mode.isEmpty else { throw DemoError(description: usage) }
            mode = arg
        default:
            throw DemoError(description: usage)
        }
    }
    let count = seconds * Int(tempo)
    if mode == "--dry-run" {
        precondition(strength(0, count: count) == 0 && strength(count - 1, count: count) < 0.0001)
        precondition((0..<count).allSatisfy { (0...0.30).contains(strength($0, count: count)) })
        if reference {
            let samples = (0...1000).map { Double($0) * Double(seconds) / 1000 }
            precondition(samples.allSatisfy { (30...32).contains(referenceRhythm(at: $0)) && (0...0.30).contains(referenceLevel(at: $0, duration: Double(seconds))) })
        }
        let profile = reference ? "B: 30–32 Hz" : "A: 27 Hz"
        print("OK: \(seconds) s, \(profile) pulse rhythm, 180 Hz carrier, strength capped at 30%.")
    } else {
        try play(probe: mode == "--probe", count: count, reference: reference)
    }
} catch {
    fputs("Mac Purr: \(error)\n", stderr)
    exit(1)
}
