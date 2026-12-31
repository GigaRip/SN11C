// -----------------------------------------------------------------------------
// Copyright © 2026 GigaRip LLC.
//
// Licensed under the MIT License or the Apache License, Version 2.0, at your
// option. See LICENSE-MIT and LICENSE-APACHE in the repository root.
//
// SPDX-License-Identifier: MIT OR Apache-2.0
// -----------------------------------------------------------------------------

import Foundation

/// Keystroke programming: memory, editing, and execution.
extension Calculator {
    /// Subroutines can be nested four deep.
    static let maxReturns = 4

    // MARK: - Memory allocation

    /// Storage registers given over to program lines: one for every seven lines past the
    /// first 63, taken from R.9 downward.
    var registersTaken: Int {
        max(0, (program.count - Self.freeLines + Self.linesPerRegister - 1) / Self.linesPerRegister)
    }

    /// The number of the highest storage register left, or -1 when programs have them all.
    var highestRegister: Int { registers.count - 1 - registersTaken }

    /// Lines that can be keyed in before another register is taken.
    var linesBeforeNextRegister: Int {
        Self.freeLines + registersTaken * Self.linesPerRegister - program.count
    }

    // MARK: - Program mode: keying in and editing

    /// Records an instruction, or carries out one of the functions that edit the program.
    mutating func programEntry(_ op: Op) -> Bool {
        switch op {
        case .programMode:
            programMode = false
        case .sst:
            pc = pc >= program.count ? 0 : pc + 1
        case .bst:
            pc = pc == 0 ? program.count : pc - 1
        case .backspace:
            if pc > 0 {
                program.remove(at: pc - 1)
                pc -= 1
                // A line deleted drops pending returns, as one keyed in does.
                returnStack = []
            }
        case .clearProgram:
            program = []
            resetProgramPosition()
        case .gotoLine(let line):
            if line <= program.count {
                // GTO drops pending returns in Program mode too.
                resetProgramPosition()
                pc = line
            } else {
                error = 4
            }
        case .memory:
            transient = .memory
        case .user:
            userMode.toggle()
        case .clearPrefix:
            break
        case .setFlag(let flag) where flag >= flags.count, .clearFlag(let flag) where flag >= flags.count,
             .testFlag(let flag) where flag >= flags.count:
            error = 6
        default:
            guard program.count < Self.maxLines else {
                error = 4
                return true
            }
            var op = op
            // A program holds SCI and ENG with seven digits at most: 8 and 9 are recorded as 7.
            if case .display(let format, let digits) = op, format != .fix { op = .display(format, min(digits, 7)) }
            // New lines go in after the one on display, which then becomes the new line.
            program.insert(op, at: pc)
            pc += 1
            returnStack = []
            // A register taken for program lines loses what it held.
            let highest = highestRegister
            for index in registers.indices where index > highest { registers[index] = .zero }
        }
        return true
    }

    // MARK: - Execution

    /// Runs the program until it stops. The app steps the program itself so it
    /// can show progress; this is for tests and anything else that wants the result.
    mutating func run(maxSteps: Int = 5_000_000) {
        var steps = 0
        while running, steps < maxSteps {
            if pausing { pausing = false }
            step()
            steps += 1
        }
    }

    /// Executes the instruction on the current line and moves to the next.
    mutating func step() {
        pausing = false
        if pc == 0 { pc = 1 }
        let line = pc
        do {
            guard pc <= program.count else {
                // The end of memory acts as RTN, and like RTN it ends a number being keyed in
                // and enables stack lift.
                endEntry()
                enableLift()
                returnFromSubroutine()
                return
            }
            pc += 1
            overflowed = false
            try perform(program[line - 1], inProgram: true)
            if overflowed {
                // An overflow halts the program on the line that caused it.
                running = false
                pc = line
            }
        } catch let failure as CalcError {
            error = failure.code
        } catch {}
        if error != nil {
            // Stop on the line that failed so it can be inspected in Program mode.
            pc = min(line, program.count)
            running = false
            entering = false
        }
        // Stopped past the last line, the program is at the end of memory: line 000.
        if !running, pc > program.count { pc = 0 }
    }

    /// RTN: back to the line after the GSB. With nothing to return to, the program stops
    /// at line 000. A GSB on the last line returns to the end of memory, which is a return
    /// again at once, whether the program is running or being stepped.
    mutating func returnFromSubroutine() {
        while let line = returnStack.popLast() {
            if line <= program.count {
                pc = line
                return
            }
        }
        pc = 0
        running = false
    }

    /// The line a GTO or GSB goes to. `nil` takes it from the Index register: a label
    /// if the number there is positive, 10 to 14 standing for A to E, and a line number
    /// if it is negative.
    func target(of label: Int?) throws -> Int {
        if let label { return try findLabel(label) }
        guard let number = indexRegister.integerValue else { throw CalcError(code: 4) }
        if number < 0 {
            guard -number <= program.count else { throw CalcError(code: 4) }
            return -number
        }
        guard number <= 14 else { throw CalcError(code: 4) }
        return try findLabel(number)
    }

    /// Searches downward from the current line, wrapping at the end of memory, for a label.
    func findLabel(_ label: Int) throws -> Int {
        let count = program.count
        for offset in 0..<count {
            let line = (max(pc, 1) - 1 + offset) % count + 1
            if program[line - 1] == .label(label) { return line }
        }
        throw CalcError(code: 4)
    }

    // MARK: - Display

    /// A program line as shown in Program mode: `001-42,21,11`.
    func lineCells(_ line: Int) -> [LCD.Cell] {
        var cells = [LCD.Cell](repeating: LCD.Cell(), count: LCD.cellCount)
        for (index, character) in (String(format: "%03d", line) + "-").enumerated() {
            cells[index + 1].char = character
        }
        guard line > 0, line <= program.count else { return cells }

        /// Writes a code so that it ends at `end`. A code with a point has it in the position before its digit.
        func place(_ code: String, endingAt end: Int) -> Int {
            var position = end
            for character in code.reversed() {
                if character == "." {
                    cells[position].dot = true
                } else {
                    cells[position].char = character
                }
                position -= 1
            }
            return position
        }

        let codes = program[line - 1].codes
        if codes.count == 3 {
            // Three codes are packed into two positions each, with commas between.
            for (code, end) in zip(codes, [6, 8, 10]) {
                _ = place(code, endingAt: end)
                if end != 10 { cells[end].comma = true }
            }
        } else {
            // One or two codes sit right-justified with a single blank between them.
            var position = 10
            for code in codes.reversed() {
                position = place(code, endingAt: position)
                if !code.hasPrefix(".") { position -= 1 }
            }
        }
        return cells
    }
}
