// -----------------------------------------------------------------------------
// Copyright © 2026 GigaRip LLC.
//
// Licensed under the MIT License or the Apache License, Version 2.0, at your
// option. See LICENSE-MIT and LICENSE-APACHE in the repository root.
//
// SPDX-License-Identifier: MIT OR Apache-2.0
// -----------------------------------------------------------------------------

import Foundation

/// The 39 physical keys, named by their primary legend.
enum Key: String, CaseIterable, Codable, Hashable {
    case sqrt, ex, tenx, yx, inv, chs, d7, d8, d9, divide
    case sst, gto, sin, cos, tan, eex, d4, d5, d6, multiply
    case rs, gsb, rollDown, swap, bsp, enter, d1, d2, d3, subtract
    case on, shiftF, shiftG, sto, rcl, d0, dot, sigmaPlus, add

    /// Keycode shown in Program mode: the digit for digit keys, otherwise row then column.
    var keycode: String {
        if let digit { return String(digit) }
        switch self {
        case .sqrt: return "11"
        case .ex: return "12"
        case .tenx: return "13"
        case .yx: return "14"
        case .inv: return "15"
        case .chs: return "16"
        case .divide: return "10"
        case .sst: return "21"
        case .gto: return "22"
        case .sin: return "23"
        case .cos: return "24"
        case .tan: return "25"
        case .eex: return "26"
        case .multiply: return "20"
        case .rs: return "31"
        case .gsb: return "32"
        case .rollDown: return "33"
        case .swap: return "34"
        case .bsp: return "35"
        case .enter: return "36"
        case .subtract: return "30"
        case .on: return "41"
        case .shiftF: return "42"
        case .shiftG: return "43"
        case .sto: return "44"
        case .rcl: return "45"
        case .dot: return "48"
        case .sigmaPlus: return "49"
        default: return "40"
        }
    }

    /// Value of the key when used as a digit.
    var digit: Int? {
        switch self {
        case .d0: 0
        case .d1: 1
        case .d2: 2
        case .d3: 3
        case .d4: 4
        case .d5: 5
        case .d6: 6
        case .d7: 7
        case .d8: 8
        case .d9: 9
        default: nil
        }
    }

    /// 0–4 for the five keys whose gold legends are the letters A to E.
    var letter: Int? {
        switch self {
        case .sqrt: 0
        case .ex: 1
        case .tenx: 2
        case .yx: 3
        case .inv: 4
        default: nil
        }
    }
}

/// What the LCD shows: a sign position plus ten digit positions, and annunciators.
struct LCD: Equatable {
    struct Cell: Equatable {
        var char: Character = " "
        var dot = false
        var comma = false
    }

    static let cellCount = 11

    var cells = [Cell](repeating: Cell(), count: LCD.cellCount)
    var user = false
    var f = false
    var g = false
    var rad = false
    var grad = false
    var complex = false
    var prgm = false
    /// On the glass, which all the Voyager calculators share, and lit only by the self-test.
    var begin = false
    var dmy = false

    /// What the self-test ends on: every segment, comma and annunciator.
    static var everythingLit: LCD {
        var display = LCD()
        display.cells[0].char = "-"
        for index in 1..<cellCount {
            display.cells[index] = Cell(char: "8", dot: false, comma: true)
        }
        display.user = true
        display.f = true
        display.g = true
        display.begin = true
        display.grad = true
        display.dmy = true
        display.complex = true
        display.prgm = true
        return display
    }

    /// Plain-text rendering with surrounding blanks trimmed, such as `"-1.2346"` or `"A      2  3"`.
    var text: String {
        var s = ""
        for cell in cells {
            if cell.dot && cell.char == " " {
                s += " ."
            } else {
                s.append(cell.char)
                if cell.dot { s += "." }
                if cell.comma { s += "," }
            }
        }
        return s.trimmingCharacters(in: .whitespaces)
    }
}

/// HP-11C calculator engine.
struct Calculator: Codable, Equatable {
    enum TrigMode: String, Codable { case degrees, radians, grads }

    enum Transient: Codable, Equatable {
        case text(String)
        /// A program line shown in Run mode while SST or BST is held.
        case line(Int)
        /// The MEM display, shown while the key is held.
        case memory
    }

    /// What a key held in Run mode will do when it is released.
    enum HeldAction: String, Codable {
        /// SST: execute the line on display.
        case step
        /// R/S, GSB or a label key: start the program.
        case run
    }

    struct CalcError: Error {
        let code: Int
    }

    /// Program memory holds 63 lines before it starts taking storage registers, and 203 at most.
    static let freeLines = 63
    static let maxLines = 203
    static let linesPerRegister = 7

    var x = DecimalFloat.zero
    var y = DecimalFloat.zero
    var z = DecimalFloat.zero
    var t = DecimalFloat.zero
    var lastX = DecimalFloat.zero

    /// R0 to R9, then R.0 to R.9 as 10 to 19. Those above `highestRegister` hold program lines.
    var registers = [DecimalFloat](repeating: .zero, count: 20)
    var indexRegister = DecimalFloat.zero

    var flags = [Bool](repeating: false, count: 2)
    var trigMode = TrigMode.degrees
    var format = DecimalFloat.Format.fix
    var places = 4
    var userMode = false
    var randomSeed: UInt64 = 0

    /// Program memory. Line 000 is the top of memory; line n holds `program[n - 1]`.
    var program: [Op] = []
    /// The current line: shown in Program mode, and the next to execute in Run mode.
    var pc = 0
    /// Lines to return to.
    var returnStack: [Int] = []
    var programMode = false
    var running = false
    /// Set by PSE so the app can hold the display for a moment before continuing.
    var pausing = false
    /// Set when an answer was past the largest number, which halts a running program.
    var overflowed = false

    /// Keys pressed so far towards the instruction being keyed in.
    var entryKeys: [Key] = []
    /// Set when f is pressed after another prefix key.
    var fAfterPrefix: Bool?
    /// The keys a prefix takes by their gold legends: A to E, (i), I and RAN#.
    static let goldOperands: Set<Key> = [.sqrt, .ex, .tenx, .yx, .inv, .cos, .tan, .enter]
    var entering = false
    var entry = NumberEntry()
    var liftEnabled = true
    var error: Int?
    /// Continuous Memory has just been reset.
    var powerError = false
    /// What the display shows only while a key is down.
    var transient: Transient?
    var heldAction: HeldAction?
    var isOn = true
    /// Set by ON `.`: the decimal point shows as a comma and the digit separators as points.
    var marksSwapped = false
    /// Set while the ON press that switched the calculator on is still down: true until
    /// another key has been pressed with it, false after.
    var wakingWithOn: Bool?
    /// Set by ON `×`, the self-test: every segment and annunciator shows until a key is
    /// pressed. Optional so that states saved before it existed still load.
    var selfTest: Bool?

    // MARK: - Key handling

    /// A key pressed and released at once. Displays that exist only while a key is held
    /// are gone afterwards; use `keyDown` and `keyUp` to see them.
    @discardableResult
    mutating func press(_ key: Key) -> Bool {
        let handled = keyDown(key)
        keyUp()
        return handled
    }

    /// The key is released: held displays go away, and SST, R/S and GSB now act.
    mutating func keyUp() {
        wakingWithOn = nil
        transient = nil
        switch heldAction {
        case .step:
            // Passing line 000 is the whole of the step.
            if !leaveEndOfMemory() { step() }
            // SST takes one line and stops, and a PSE that was stepped is over with it.
            running = false
            pausing = false
            // Past the last line is the end of memory, which shows as line 000.
            if pc > program.count { pc = 0 }
        case .run:
            leaveEndOfMemory()
            running = true
        case nil: break
        }
        heldAction = nil
    }

    /// SST or R/S at the end of memory, which is where line 000 is: the end is a return, so
    /// digit entry ends and a pending return is taken before anything runs. With none
    /// pending, line 001 is next.
    ///
    /// A GSB on the last line leaves a return to the end of memory itself. Taking that one
    /// goes to line 000, which is passed like a line that does nothing but enable stack
    /// lift: line 001 is next, and any other returns stay pending. Returns true when that
    /// has happened.
    @discardableResult
    private mutating func leaveEndOfMemory() -> Bool {
        guard pc == 0 || pc > program.count else { return false }
        endEntry()
        guard let pending = returnStack.popLast() else {
            pc = 0
            return false
        }
        if pending > program.count {
            pc = 1
            enableLift()
            return true
        }
        pc = pending
        return false
    }

    /// The key goes down. Returns false if the key did nothing.
    @discardableResult
    mutating func keyDown(_ key: Key) -> Bool {
        transient = nil
        heldAction = nil
        pausing = false
        if key == .on {
            isOn.toggle()
            entryKeys = []
            fAfterPrefix = nil
            error = nil
            powerError = false
            entering = false
            programMode = false
            wakingWithOn = isOn
            selfTest = nil
            return true
        }
        guard isOn else { return true }
        if wakingWithOn != nil {
            if wakingWithOn == true {
                // ON `.` swaps the point and the comma, ON `×` shows the self-test's
                // display, and ON `−` resets Continuous Memory.
                if key == .dot { marksSwapped.toggle() }
                if key == .multiply { selfTest = true }
                if key == .subtract {
                    self = Calculator()
                    powerError = true
                }
            }
            wakingWithOn = false
            return true
        }
        if selfTest == true {
            // The key that ends the self-test's display does nothing else.
            selfTest = nil
            return true
        }
        if powerError {
            powerError = false
            return true
        }
        if error != nil {
            error = nil
            entryKeys = []
            fAfterPrefix = nil
            return true
        }
        if running {
            // Any key halts a running program. The original does not look at the keyboard
            // while a program is keying a number in: the number is finished, by the line
            // after it, before the program stops.
            var lines = 0
            while running, entering, error == nil, lines < 100 {
                step()
                lines += 1
            }
            running = false
            if pc > program.count { pc = 0 }
            return true
        }
        return handle(key)
    }

    /// Adds a key to the sequence being keyed in, and acts once it makes a whole instruction.
    private mutating func handle(_ key: Key) -> Bool {
        if key == .shiftF {
            // After another prefix, f is kept to one side until the next key shows what it is for.
            if entryKeys.isEmpty || entryKeys.last == .shiftF || entryKeys.last == .shiftG || fAfterPrefix == true {
                // A second f, or f after g, drops whatever came before.
                entryKeys = [.shiftF]
                fAfterPrefix = nil
            } else {
                fAfterPrefix = true
            }
            return true
        }
        if key == .shiftG {
            // g starts afresh wherever it is pressed.
            entryKeys = [.shiftG]
            fAfterPrefix = nil
            return true
        }
        if fAfterPrefix == true {
            // The f is unnecessary before a key the prefix takes by its gold legend, as in
            // STO f A. Before any other key it starts afresh, as in STO f 5, which is f 5.
            fAfterPrefix = nil
            // That goes for HYP too, which takes COS and TAN by their own names.
            var kept = Self.goldOperands.contains(key)
            if kept, case .invalid = Op.classify(entryKeys + [key], user: userMode) { kept = false }
            if !kept { entryKeys = [.shiftF] }
        }
        entryKeys.append(key)
        switch Op.classify(entryKeys, user: userMode) {
        case .incomplete:
            return true
        case .invalid:
            // A key that doesn't belong to the sequence ends it and acts on its own, or
            // with the shift key that came just before it.
            let hadPrefix = entryKeys.count > 1
            let shift = entryKeys.dropLast().last.flatMap { $0 == .shiftF || $0 == .shiftG ? $0 : nil }
            let hadMoreThanShift = entryKeys.count > 2
            entryKeys = []
            if key == .bsp, hadPrefix, !programMode {
                // ← after a prefix that does not take it clears X, even when a number is
                // still being keyed in.
                clearX()
                return true
            }
            if let shift, hadMoreThanShift {
                entryKeys = [shift]
                return handle(key)
            }
            return hadPrefix ? handle(key) : false
        case .op(let op):
            entryKeys = []
            if programMode { return programEntry(op) }
            keyboard(op)
            return true
        }
    }

    /// Executes an instruction keyed in Run mode.
    mutating func keyboard(_ op: Op) {
        do {
            switch op {
            case .backspace:
                backspace()
            case .gotoLine(let line):
                endEntry()
                guard line <= program.count else { throw CalcError(code: 4) }
                // GTO from the keyboard drops pending returns.
                resetProgramPosition()
                pc = line
            case .gto:
                try perform(op, inProgram: false)
                let line = pc
                resetProgramPosition()
                pc = line
            case .sst:
                // A stepped digit line carries on a number being keyed in.
                transient = .line(nextLine)
                heldAction = .step
            case .bst:
                endEntry()
                pc = pc == 0 ? program.count : pc - 1
                transient = .line(pc)
            case .programMode:
                endEntry()
                programMode = true
            case .clearProgram:
                // In Run mode this only goes to line 000, and enables stack lift.
                endEntry()
                enableLift()
                resetProgramPosition()
            case .clearPrefix:
                endEntry()
                transient = .text(DecimalFloat.padded(x.mantissa, to: 10))
            case .memory:
                endEntry()
                transient = .memory
            case .user:
                endEntry()
                userMode.toggle()
            case .fn(.runStop):
                endEntry()
                transient = .line(nextLine)
                heldAction = .run
            case .gsb(let label):
                endEntry()
                let line = try target(of: label)
                resetProgramPosition()
                pc = line
                transient = .line(line)
                heldAction = .run
                enableLift()
            default:
                try perform(op, inProgram: false)
            }
        } catch let failure as CalcError {
            error = failure.code
            entering = false
        } catch {}
    }

    /// Back to line 000 with no subroutine returns pending.
    mutating func resetProgramPosition() {
        pc = 0
        returnStack = []
    }

    // MARK: - Stack

    /// The line that will execute next. Line 000 is the end of memory as well as its top:
    /// from there it is the line a pending return goes back to, or line 001 if there is
    /// one. A return to the end of memory is to line 000.
    var nextLine: Int {
        guard pc == 0 || pc > program.count else { return pc }
        if let pending = returnStack.last { return pending > program.count ? 0 : pending }
        return program.isEmpty ? 0 : 1
    }

    mutating func endEntry() {
        entering = false
    }

    mutating func enableLift() {
        liftEnabled = true
    }

    mutating func lift() {
        t = z
        z = y
        y = x
    }

    /// A number keyed in or recalled: the stack lifts unless the last operation disabled it.
    mutating func push(_ value: DecimalFloat) {
        if liftEnabled { lift() }
        x = value
        enableLift()
    }

    /// The result of a one-number function replaces X.
    mutating func unary(_ result: DecimalFloat) {
        lastX = x
        x = result
    }

    /// The result of a two-number function replaces X and Y, and the stack drops.
    mutating func binary(_ result: DecimalFloat) {
        lastX = x
        x = result
        y = z
        z = t
    }

    /// An answer past the largest number is the largest number. A running program halts on it.
    mutating func checked(_ result: (value: DecimalFloat, overflow: Bool)) -> DecimalFloat {
        if result.overflow { overflowed = true }
        return result.value
    }

    // MARK: - Digit entry

    mutating func beginEntry() {
        guard !entering else { return }
        push(.zero)
        entry = NumberEntry()
        entering = true
    }

    mutating func updateEntry() {
        let result = entry.evaluated
        // A zero has no sign, however it was arrived at.
        if result.value.isZero { entry.negative = false }
        // A number keyed past the largest is the largest, and does not halt a program as an
        // answer that overflows does.
        x = result.value
        liftEnabled = true
        // A number keyed past either end of the range ends digit entry there, as the
        // largest number or as zero.
        let underflowed = result.value.isZero && entry.exponent != nil && entry.mantissa.contains { $0 > "0" && $0 <= "9" }
        if result.overflow || underflowed { entering = false }
    }

    mutating func enterDigit(_ digit: Int) {
        if entering, entry.exponent == nil, entry.digitCount >= 10 { return }
        beginEntry()
        if let exponent = entry.exponent {
            entry.exponent = String((exponent + String(digit)).suffix(2))
        } else {
            entry.mantissa += String(digit)
        }
        updateEntry()
    }

    mutating func enterPoint() {
        beginEntry()
        guard entry.exponent == nil, !entry.mantissa.contains(".") else { return }
        entry.mantissa += entry.mantissa.isEmpty ? "0." : "."
        updateEntry()
    }

    /// EEX. With no number keyed in, the mantissa is taken to be 1. It is ignored when the
    /// mantissa has more than seven digits before the point.
    mutating func enterExponent() {
        if entering {
            guard entry.exponent == nil else { return }
            if entry.value.isZero {
                // An exponent with no mantissa, or a mantissa of zero, is taken to be of 1.
                entry.mantissa = "1"
            } else if entry.integerDigitCount > 7 {
                return
            }
        } else {
            beginEntry()
            entry.mantissa = "1"
        }
        entry.exponent = "00"
        updateEntry()
    }

    /// ←: takes back the last digit keyed, or clears X once digit entry has ended.
    mutating func backspace() {
        if entering {
            if let exponent = entry.exponent {
                // The exponent's digits go first, then its sign, then the exponent itself.
                if exponent != "00" {
                    entry.exponent = "0" + exponent.prefix(1)
                } else if entry.exponentNegative {
                    entry.exponentNegative = false
                } else {
                    entry.exponent = nil
                }
            } else {
                entry.mantissa.removeLast()
            }
            if !entry.mantissa.isEmpty {
                updateEntry()
                return
            }
        }
        clearX()
    }

    mutating func clearX() {
        x = .zero
        entering = false
        liftEnabled = false
    }

    // MARK: - Display

    /// Numbers and program lines with the point and the comma exchanged, after ON `.`.
    private func marked(_ cells: [LCD.Cell]) -> [LCD.Cell] {
        guard marksSwapped else { return cells }
        return cells.map { LCD.Cell(char: $0.char, dot: $0.comma, comma: $0.dot) }
    }

    /// The MEM display, ` P-nn  r- .n`: the lines that can still be keyed in before another
    /// register is taken, and the highest storage register left.
    private var memoryCells: [LCD.Cell] {
        var cells = [LCD.Cell](repeating: LCD.Cell(), count: LCD.cellCount)
        let lines = String(format: "%02d", linesBeforeNextRegister)
        for (index, character) in ("P-" + lines + "  r-").enumerated() { cells[index + 1].char = character }
        let highest = highestRegister
        if highest >= 0 {
            cells[9].dot = highest >= 10
            cells[10].char = Character(String(highest % 10))
        }
        return cells
    }

    var lcd: LCD {
        var display = LCD()
        // Switched on, the display stays blank until ON is let go.
        guard isOn, wakingWithOn == nil else { return display }
        if selfTest == true { return .everythingLit }
        var shownLine: Int?
        if case .line(let line) = transient { shownLine = line }
        display.user = userMode
        display.f = entryKeys.last == .shiftF || fAfterPrefix == true
        display.g = entryKeys.last == .shiftG
        display.rad = trigMode == .radians
        display.grad = trigMode == .grads
        // A line shown in Run mode, by SST or by a key that starts a program, does not light PRGM.
        display.prgm = programMode

        var text: String?
        if powerError {
            text = " Pr Error"
        } else if let error {
            text = " Error \(error)"
        } else if case .text(let message) = transient {
            text = message
        }
        // "R" is the raised r of "running", a different shape from the r in "Error".
        if text == nil, running, shownLine == nil { text = " Running" }
        if let text {
            for (i, ch) in text.prefix(LCD.cellCount - 1).enumerated() { display.cells[i + 1].char = ch }
        } else if case .memory = transient {
            display.cells = memoryCells
        } else if programMode || shownLine != nil {
            display.cells = marked(lineCells(shownLine ?? pc))
        } else if entering {
            display.cells = marked(entry.cells)
        } else {
            display.cells = marked(x.cells(format: format, places: places))
        }
        return display
    }
}
