// -----------------------------------------------------------------------------
// Copyright © 2026 GigaRip LLC.
//
// Licensed under the MIT License or the Apache License, Version 2.0, at your
// option. See LICENSE-MIT and LICENSE-APACHE in the repository root.
//
// SPDX-License-Identifier: MIT OR Apache-2.0
// -----------------------------------------------------------------------------

import Foundation

/// A function that takes no further keys: one press, or a prefix and one press.
enum Fn: String, Codable, CaseIterable {
    case sqrt, exp, tenX, power, reciprocal, sin, cos, tan, add, subtract, multiply, divide
    case rollDown, swap, sigmaPlus, runStop
    case pi, xLessEqualY, xGreaterY, xNotEqualY, xEqualY, toRectangular, pse, clearSigma, clearReg
    case random, permutations, toHMS, toRadians, frac, factorial, yHat, linearRegression
    case square, ln, log, percent, deltaPercent, abs, deg, rad, grad, xLessZero
    case asin, acos, atan, toPolar, xGreaterZero, rtn, rollUp, round, lastX, combinations
    case toHours, toDegrees, xNotEqualZero, int, mean, standardDeviation, sigmaMinus, xEqualZero

    static let plain: [Key: Fn] = [
        .sqrt: .sqrt, .ex: .exp, .tenx: .tenX, .yx: .power, .inv: .reciprocal,
        .sin: .sin, .cos: .cos, .tan: .tan, .add: .add, .subtract: .subtract,
        .multiply: .multiply, .divide: .divide, .rollDown: .rollDown, .swap: .swap,
        .sigmaPlus: .sigmaPlus, .rs: .runStop,
    ]
    static let gold: [Key: Fn] = [
        .chs: .pi, .divide: .xLessEqualY, .multiply: .xGreaterY, .subtract: .xNotEqualY, .add: .xEqualY,
        .eex: .toRectangular, .rs: .pse, .gsb: .clearSigma, .swap: .clearReg, .enter: .random,
        .d1: .permutations, .d2: .toHMS, .d3: .toRadians, .sto: .frac, .d0: .factorial,
        .dot: .yHat, .sigmaPlus: .linearRegression,
    ]
    static let blue: [Key: Fn] = [
        .sqrt: .square, .ex: .ln, .tenx: .log, .yx: .percent, .inv: .deltaPercent, .chs: .abs,
        .d7: .deg, .d8: .rad, .d9: .grad, .divide: .xLessZero, .sin: .asin, .cos: .acos,
        .tan: .atan, .eex: .toPolar, .multiply: .xGreaterZero, .gsb: .rtn, .rollDown: .rollUp,
        .swap: .round, .enter: .lastX, .d1: .combinations, .d2: .toHours, .d3: .toDegrees,
        .subtract: .xNotEqualZero, .sto: .int, .d0: .mean, .dot: .standardDeviation,
        .sigmaPlus: .sigmaMinus, .add: .xEqualZero,
    ]

    private static let allCodes: [Fn: [String]] = {
        var codes: [Fn: [String]] = [:]
        for (key, fn) in plain { codes[fn] = [key.keycode] }
        for (key, fn) in gold { codes[fn] = ["42", key.keycode] }
        for (key, fn) in blue { codes[fn] = ["43", key.keycode] }
        return codes
    }()

    var codes: [String] { Self.allCodes[self] ?? [] }

    /// The functions that leave stack lift as it was.
    var isNeutral: Bool {
        switch self {
        case .deg, .rad, .grad, .runStop, .pse, .clearReg, .clearSigma: true
        default: false
        }
    }
}

/// How a storage instruction names where the number is kept.
enum Register: Codable, Equatable {
    /// R0 to R9, and R.0 to R.9 as 10 to 19.
    case direct(Int)
    /// The Index register itself.
    case index
    /// The register that the Index register points to.
    case indirect

    var code: String {
        switch self {
        case .direct(let number): Op.digitCode(number)
        case .index: "25"
        case .indirect: "24"
        }
    }
}

enum Arithmetic: String, Codable {
    case add, subtract, multiply, divide

    var code: String {
        switch self {
        case .add: "40"
        case .subtract: "30"
        case .multiply: "20"
        case .divide: "10"
        }
    }
}

enum Trig: String, Codable {
    case sin, cos, tan

    var code: String {
        switch self {
        case .sin: "23"
        case .cos: "24"
        case .tan: "25"
        }
    }
}

/// One whole instruction, decoded from the keys that make it up.
///
/// Labels are numbered 0–9, then 10–14 for A to E, the same numbering the Index register
/// uses for indirect branching. Where GTO and GSB take their label from the Index
/// register instead, it is `nil`.
enum Op: Codable, Equatable {
    case digit(Int), dot, eex, chs, enter, clx
    case fn(Fn)
    case sto(Register, Arithmetic?), rcl(Register)
    case stoRandom, rclSigma
    case exchangeIndex, exchangeIndirect, dse, isg
    case display(DecimalFloat.Format, Int)
    case setFlag(Int), clearFlag(Int), testFlag(Int)
    case label(Int), gto(Int?), gsb(Int?)
    case hyperbolic(Trig), inverseHyperbolic(Trig)

    // The rest cannot be recorded in a program.
    case backspace, gotoLine(Int), sst, bst, programMode, clearProgram, clearPrefix, memory, user

    enum Parse {
        case incomplete
        case invalid
        case op(Op)
    }

    var isProgrammable: Bool {
        switch self {
        case .backspace, .gotoLine, .sst, .bst, .programMode, .clearProgram, .clearPrefix, .memory, .user:
            false
        default: true
        }
    }

    /// True for the instructions that leave stack lift as it was.
    var isNeutral: Bool {
        switch self {
        case .fn(let fn): fn.isNeutral
        case .display: true
        default: false
        }
    }

    // MARK: - Decoding keys

    /// Decides whether the keys pressed so far form a whole instruction or only the start of one.
    static func classify(_ keys: [Key], user: Bool) -> Parse {
        let rest = keys.dropFirst()
        switch keys[0] {
        case .shiftF:
            guard let key = rest.first else { return .incomplete }
            return gold(key, rest.dropFirst(), user: user)
        case .shiftG:
            guard let key = rest.first else { return .incomplete }
            return blue(key, rest.dropFirst())
        default:
            return plain(keys[0], rest, user: user)
        }
    }

    private static func plain(_ key: Key, _ rest: ArraySlice<Key>, user: Bool) -> Parse {
        if let digit = key.digit { return .op(.digit(digit)) }
        if let letter = key.letter, user { return .op(.gsb(10 + letter)) }
        switch key {
        case .dot: return .op(.dot)
        case .eex: return .op(.eex)
        case .chs: return .op(.chs)
        case .enter: return .op(.enter)
        case .bsp: return .op(.backspace)
        case .sst: return .op(.sst)
        case .gto:
            guard let next = rest.first else { return .incomplete }
            if next == .dot {
                // GTO . nnn goes to a line number.
                var line = 0
                for digitKey in rest.dropFirst() {
                    guard let digit = digitKey.digit else { return .invalid }
                    line = line * 10 + digit
                }
                return rest.count == 4 ? .op(.gotoLine(line)) : .incomplete
            }
            if next == .tan { return .op(.gto(nil)) }
            return label(rest) { .gto($0) }
        case .gsb:
            guard let next = rest.first else { return .incomplete }
            if next == .tan { return .op(.gsb(nil)) }
            return label(rest) { .gsb($0) }
        case .sto:
            guard let next = rest.first else { return .incomplete }
            switch next {
            case .add, .subtract, .multiply, .divide:
                let arithmetic: Arithmetic =
                    next == .add ? .add : next == .subtract ? .subtract : next == .multiply ? .multiply : .divide
                // Storage arithmetic reaches R0 to R9 and the register the Index register points to.
                guard let target = rest.dropFirst().first else { return .incomplete }
                if let digit = target.digit { return .op(.sto(.direct(digit), arithmetic)) }
                if target == .cos { return .op(.sto(.indirect, arithmetic)) }
                return .invalid
            case .enter:
                return .op(.stoRandom)
            default:
                return register(rest) { .sto($0, nil) }
            }
        case .rcl:
            // RCL Σ+ recalls the sums of x and of y.
            if rest.first == .sigmaPlus { return .op(.rclSigma) }
            return register(rest) { .rcl($0) }
        default:
            guard let fn = Fn.plain[key] else { return .invalid }
            return .op(.fn(fn))
        }
    }

    private static func gold(_ key: Key, _ rest: ArraySlice<Key>, user: Bool) -> Parse {
        if let letter = key.letter {
            // In User mode the gold shift gives these five keys their primary functions back.
            if user, let fn = Fn.plain[key] { return .op(.fn(fn)) }
            return .op(.gsb(10 + letter))
        }
        switch key {
        case .d7: return digit(rest) { .display(.fix, $0) }
        case .d8: return digit(rest) { .display(.sci, $0) }
        case .d9: return digit(rest) { .display(.eng, $0) }
        case .sst: return label(rest) { .label($0) }
        case .gto: return trig(rest) { .hyperbolic($0) }
        case .sin: return .op(.exchangeIndirect)
        case .cos: return .op(.rcl(.indirect))
        case .tan: return .op(.rcl(.index))
        case .d4: return .op(.exchangeIndex)
        case .d5: return .op(.dse)
        case .d6: return .op(.isg)
        case .rollDown: return .op(.clearProgram)
        case .bsp: return .op(.clearPrefix)
        case .rcl: return .op(.user)
        default:
            guard let fn = Fn.gold[key] else { return .invalid }
            return .op(.fn(fn))
        }
    }

    private static func blue(_ key: Key, _ rest: ArraySlice<Key>) -> Parse {
        switch key {
        case .gto: return trig(rest) { .inverseHyperbolic($0) }
        case .d4: return digit(rest) { .setFlag($0) }
        case .d5: return digit(rest) { .clearFlag($0) }
        case .d6: return digit(rest) { .testFlag($0) }
        case .sst: return .op(.bst)
        case .rs: return .op(.programMode)
        case .rcl: return .op(.memory)
        case .bsp: return .op(.clx)
        default:
            guard let fn = Fn.blue[key] else { return .invalid }
            return .op(.fn(fn))
        }
    }

    /// A label: a digit or a letter key.
    private static func label(_ keys: ArraySlice<Key>, _ make: (Int) -> Op) -> Parse {
        guard let key = keys.first else { return .incomplete }
        if let digit = key.digit { return .op(make(digit)) }
        if let letter = key.letter { return .op(make(10 + letter)) }
        return .invalid
    }

    /// A storage register: a digit, a point and a digit, I or (i).
    private static func register(_ keys: ArraySlice<Key>, _ make: (Register) -> Op) -> Parse {
        guard let key = keys.first else { return .incomplete }
        if let digit = key.digit { return .op(make(.direct(digit))) }
        if key == .tan { return .op(make(.index)) }
        if key == .cos { return .op(make(.indirect)) }
        guard key == .dot else { return .invalid }
        guard let next = keys.dropFirst().first else { return .incomplete }
        guard let digit = next.digit else { return .invalid }
        return .op(make(.direct(10 + digit)))
    }

    private static func digit(_ keys: ArraySlice<Key>, _ make: (Int) -> Op) -> Parse {
        guard let key = keys.first else { return .incomplete }
        guard let digit = key.digit else { return .invalid }
        return .op(make(digit))
    }

    private static func trig(_ keys: ArraySlice<Key>, _ make: (Trig) -> Op) -> Parse {
        guard let key = keys.first else { return .incomplete }
        switch key {
        case .sin: return .op(make(.sin))
        case .cos: return .op(make(.cos))
        case .tan: return .op(make(.tan))
        default: return .invalid
        }
    }

    // MARK: - Keycodes

    /// A register number as a keycode: `5`, or `.5` for 15.
    static func digitCode(_ number: Int) -> String {
        number < 10 ? String(number) : "." + String(number - 10)
    }

    private static func labelCode(_ label: Int?) -> String {
        guard let label else { return "25" }
        return label >= 10 ? String(11 + label - 10) : String(label)
    }

    /// The keycodes shown for the instruction in Program mode. A code that begins with
    /// a point is a digit with the point in front of it.
    var codes: [String] {
        switch self {
        case .digit(let digit): return [String(digit)]
        case .dot: return ["48"]
        case .eex: return ["26"]
        case .chs: return ["16"]
        case .enter: return ["36"]
        case .clx: return ["43", "35"]
        case .fn(let fn): return fn.codes
        case .sto(let register, let arithmetic): return ["44"] + (arithmetic.map { [$0.code] } ?? []) + [register.code]
        case .rcl(let register): return ["45", register.code]
        case .stoRandom: return ["44", "36"]
        case .rclSigma: return ["45", "49"]
        case .exchangeIndex: return ["42", "4"]
        case .exchangeIndirect: return ["42", "23"]
        case .dse: return ["42", "5"]
        case .isg: return ["42", "6"]
        case .display(let format, let places):
            return ["42", format == .fix ? "7" : format == .sci ? "8" : "9", String(places)]
        case .setFlag(let flag): return ["43", "4", String(flag)]
        case .clearFlag(let flag): return ["43", "5", String(flag)]
        case .testFlag(let flag): return ["43", "6", String(flag)]
        case .label(let label): return ["42", "21", Self.labelCode(label)]
        case .gto(let label): return ["22", Self.labelCode(label)]
        case .gsb(let label): return ["32", Self.labelCode(label)]
        case .hyperbolic(let trig): return ["42", "22", trig.code]
        case .inverseHyperbolic(let trig): return ["43", "22", trig.code]
        default: return []
        }
    }
}
