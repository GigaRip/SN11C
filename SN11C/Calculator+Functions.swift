// -----------------------------------------------------------------------------
// Copyright © 2026 GigaRip LLC.
//
// Licensed under the MIT License or the Apache License, Version 2.0, at your
// option. See LICENSE-MIT and LICENSE-APACHE in the repository root.
//
// SPDX-License-Identifier: MIT OR Apache-2.0
// -----------------------------------------------------------------------------

import Foundation

/// Executing instructions: the stack, the numeric functions, storage and flags.
extension Calculator {
    private static let math = CalcError(code: 0)

    /// Executes one instruction, from the keyboard or as a line of a running program.
    mutating func perform(_ op: Op, inProgram: Bool) throws {
        switch op {
        case .digit(let digit):
            enterDigit(digit)
            return
        case .dot:
            enterPoint()
            return
        case .eex:
            enterExponent()
            return
        case .chs where entering:
            if entry.exponent != nil {
                entry.exponentNegative.toggle()
            } else if !entry.value.isZero {
                entry.negative.toggle()
            }
            updateEntry()
            return
        case .enter:
            endEntry()
            lift()
            liftEnabled = false
            return
        case .clx:
            clearX()
            return
        default:
            break
        }

        endEntry()
        switch op {
        case .chs:
            // Changing the sign of zero does nothing at all, stack lift included.
            if x.isZero { return }
            x = x.negated
        case .fn(let fn):
            if try function(fn, inProgram: inProgram) { return }
        case .sto(let register, let arithmetic):
            let index = try locate(register)
            if let arithmetic {
                // An answer too large for the register is Error 1, and the register keeps its number.
                let result = try arithmeticResult(arithmetic, read(index), x)
                guard !result.overflow else { throw CalcError(code: 1) }
                write(index, result.value)
            } else {
                write(index, x)
            }
        case .rcl(let register):
            push(read(try locate(register)))
        case .rclSigma:
            let sumX = try statistic(1), sumY = try statistic(3)
            pushPair(x: sumX, y: sumY)
        case .stoRandom:
            // The seed is the number's ten digits taken as a fraction: 12.5 gives 0.125. A
            // number below one is used as it is, to ten decimal places.
            randomSeed = x.exponent >= 0
                ? x.mantissa
                : (x.exponent < -10 ? 0 : x.mantissa / UInt64(DecimalFloat.pow10(-x.exponent - 1)))
        case .exchangeIndex:
            swap(&x, &indexRegister)
        case .exchangeIndirect:
            let index = try locate(.indirect)
            let stored = read(index)
            write(index, x)
            x = stored
        case .dse:
            if count(by: -1) { skipLine(inProgram) }
        case .isg:
            if count(by: 1) { skipLine(inProgram) }
        case .display(let newFormat, let digits):
            format = newFormat
            places = digits
        case .setFlag(let flag):
            try checkFlag(flag)
            flags[flag] = true
        case .clearFlag(let flag):
            try checkFlag(flag)
            flags[flag] = false
        case .testFlag(let flag):
            try checkFlag(flag)
            if !flags[flag] { skipLine(inProgram) }
        case .label:
            break
        case .gto(let label):
            pc = try target(of: label)
        case .gsb(let label):
            let line = try target(of: label)
            guard returnStack.count < Self.maxReturns else {
                // A call one too deep has enabled stack lift by the time it fails.
                enableLift()
                throw CalcError(code: 5)
            }
            returnStack.append(pc)
            pc = line
        case .hyperbolic(let trig):
            switch trig {
            case .sin: unary(try taken(Firmware.realSinh(x)))
            case .cos: unary(try taken(Firmware.realCosh(x)))
            case .tan: unary(try taken(Firmware.realTanh(x)))
            }
        case .inverseHyperbolic(let trig):
            switch trig {
            case .sin: unary(try taken(Firmware.realAsinh(x)))
            case .cos: unary(try taken(Firmware.realAcosh(x)))
            case .tan: unary(try taken(Firmware.realAtanh(x)))
            }
        default:
            break
        }
        if !op.isNeutral { enableLift() }
    }

    /// Executes a function that takes no further keys. Returns true if it has already
    /// settled stack lift itself.
    private mutating func function(_ fn: Fn, inProgram: Bool) throws -> Bool {
        let mode = firmwareAngleMode
        switch fn {
        // Stack.
        case .rollDown:
            (x, y, z, t) = (y, z, t, x)
        case .rollUp:
            (x, y, z, t) = (t, x, y, z)
        case .swap:
            swap(&x, &y)
        case .lastX:
            push(lastX)
        case .pi:
            push(.pi)

        // Arithmetic.
        case .add: binary(try combine(.add, y, x))
        case .subtract: binary(try combine(.subtract, y, x))
        case .multiply: binary(try combine(.multiply, y, x))
        case .divide: binary(try combine(.divide, y, x))

        // One-number functions.
        case .sqrt: unary(try taken(Firmware.realSqrt(x)))
        case .square: unary(try taken(Firmware.realSquare(x)))
        case .reciprocal: unary(try taken(Firmware.realReciprocal(x)))
        case .exp: unary(try taken(Firmware.realExp(x)))
        case .ln: unary(try taken(Firmware.realLn(x)))
        case .tenX: unary(try taken(Firmware.realTenToX(x)))
        case .log: unary(try taken(Firmware.realLog(x)))
        case .abs: unary(x.magnitude)
        case .int: unary(x.integerPart)
        case .frac: unary(x.fractionalPart)
        case .round: unary(roundedToDisplay(x))
        case .factorial: unary(try taken(Firmware.realFactorial(x)))
        case .sin: unary(try taken(Firmware.realSin(x, mode: mode)))
        case .cos: unary(try taken(Firmware.realCos(x, mode: mode)))
        case .tan: unary(try taken(Firmware.realTan(x, mode: mode)))
        case .asin: unary(try taken(Firmware.realAsin(x, mode: mode)))
        case .acos: unary(try taken(Firmware.realAcos(x, mode: mode)))
        case .atan: unary(try taken(Firmware.realAtan(x, mode: mode)))
        case .toHMS: unary(try taken(Firmware.realToHMS(x)))
        case .toHours: unary(try taken(Firmware.realToHours(x)))
        case .toRadians: unary(try taken(Firmware.realToRadians(x)))
        case .toDegrees: unary(try taken(Firmware.realToDegrees(x)))

        // Two-number functions.
        case .power: binary(try taken(Firmware.realPower(y: y, x: x)))
        case .percent: unary(try taken(Firmware.realPercent(y: y, x: x)))
        case .deltaPercent: unary(try taken(Firmware.realPercentChange(y: y, x: x)))
        case .toPolar:
            let result = Firmware.realToPolar(x: x, y: y, mode: mode)
            setPair(try taken(result), result.second ?? .zero)
        case .toRectangular:
            let result = Firmware.realToRectangular(x: x, y: y, mode: mode)
            setPair(try taken(result), result.second ?? .zero)
        case .permutations: binary(try taken(Firmware.realPermutations(y: y, x: x)))
        case .combinations: binary(try taken(Firmware.realCombinations(y: y, x: x)))

        // Modes.
        case .deg: trigMode = .degrees
        case .rad: trigMode = .radians
        case .grad: trigMode = .grads

        // Statistics.
        case .sigmaPlus, .sigmaMinus:
            try accumulate(removing: fn == .sigmaMinus)
            return true
        case .mean:
            let n = Extended(try statistic(0))
            guard !n.isZero else { throw CalcError(code: 2) }
            // An answer for X past the largest number halts a program; one for Y does not.
            let meanX = checked((Extended(try statistic(1)) / n).result)
            let meanY = (Extended(try statistic(3)) / n).result.value
            pushPair(x: meanX, y: meanY)
        case .standardDeviation:
            let sums = try sums()
            let fewer = sums.n - Extended(.one)
            guard !sums.n.isZero, !fewer.isZero else { throw CalcError(code: 2) }
            // Divided by n and then by n - 1, which is not always what dividing by their
            // product gives in the last digit.
            let varianceX = sums.m / sums.n / fewer, varianceY = sums.nn / sums.n / fewer
            guard !varianceX.negative, !varianceY.negative else { throw CalcError(code: 2) }
            pushPair(x: checked(varianceX.squareRoot.result), y: varianceY.squareRoot.result.value)
        case .linearRegression:
            let sums = try sums()
            guard !sums.m.isZero else { throw CalcError(code: 2) }
            let slope = (sums.p / sums.m).result.value
            // The slope is in place in Y before the intercept is worked out, so an error
            // there leaves the stack lifted with the slope in it.
            let held = x, lifting = liftEnabled
            pushPair(x: held, y: slope)
            guard !sums.n.isZero else {
                liftEnabled = lifting
                throw CalcError(code: 2)
            }
            let above: Extended = sums.m * sums.sumY
            let below: Extended = sums.p * sums.sumX
            // Divided by M and then by n, as the estimate is.
            let intercept: Extended = (above - below) / sums.m / sums.n
            x = checked(intercept.result)
        case .yHat:
            let value = Extended(x)
            let sums = try sums()
            let product = sums.m * sums.nn
            guard !sums.n.isZero, !sums.m.isZero, !product.isZero, !product.negative else { throw CalcError(code: 2) }
            let estimate = (sums.m * sums.sumY + sums.p * (sums.n * value - sums.sumX)) / sums.m / sums.n
            let correlation = sums.p / product.squareRoot
            // The estimate replaces X, and the correlation coefficient goes in above it.
            lastX = x
            t = z
            z = y
            y = correlation.result.value
            x = checked(estimate.result)
        case .clearSigma:
            try checkRegister(5)
            for index in 0...5 { registers[index] = .zero }
            x = .zero
            y = .zero
            z = .zero
            t = .zero
        case .clearReg:
            registers = [DecimalFloat](repeating: .zero, count: registers.count)
            indexRegister = .zero
        case .random:
            // The generator has the full period of 10¹⁰ whatever the seed.
            randomSeed = UInt64((UInt128(randomSeed) * 1_574_352_261 + 1_017_980_433) % 10_000_000_000)
            push(DecimalFloat.make(negative: false, coefficient: UInt128(randomSeed), scale: -10).value)

        // Tests. A test that fails skips the next line of a running program.
        case .xLessEqualY: skip(unless: DecimalFloat.compare(x, y) <= 0, inProgram)
        case .xGreaterY: skip(unless: DecimalFloat.compare(x, y) > 0, inProgram)
        case .xNotEqualY: skip(unless: x != y, inProgram)
        case .xEqualY: skip(unless: x == y, inProgram)
        case .xLessZero: skip(unless: x.sign < 0, inProgram)
        case .xGreaterZero: skip(unless: x.sign > 0, inProgram)
        case .xNotEqualZero: skip(unless: !x.isZero, inProgram)
        case .xEqualZero: skip(unless: x.isZero, inProgram)

        // Program control.
        case .runStop:
            if inProgram { running = false }
        case .pse:
            if inProgram { pausing = true }
        case .rtn:
            if inProgram {
                returnFromSubroutine()
            } else {
                resetProgramPosition()
            }
        }
        return false
    }

    private mutating func skip(unless holds: Bool, _ inProgram: Bool) {
        if !holds { skipLine(inProgram) }
    }

    /// Passes over the next line, as a test that fails does, from the keyboard as in a
    /// program. The end of memory counts as a line: a skip from the last line stops there,
    /// and a skip of the end of memory itself carries on from line 001.
    private mutating func skipLine(_ inProgram: Bool) {
        if pc == 0 || pc > program.count {
            pc = program.isEmpty ? 0 : 1
        } else {
            pc += 1
            if !inProgram, pc > program.count { pc = 0 }
        }
    }

    /// Takes an answer from the firmware's arithmetic: an error stops the function.
    private mutating func taken(_ result: Firmware.RealResult) throws -> DecimalFloat {
        if let code = result.error { throw CalcError(code: code) }
        if result.overflow { overflowed = true }
        return result.value
    }

    private var firmwareAngleMode: Firmware.AngleMode {
        switch trigMode {
        case .degrees: .degrees
        case .radians: .radians
        case .grads: .grads
        }
    }

    /// RND: the number as the display shows it.
    private func roundedToDisplay(_ value: DecimalFloat) -> DecimalFloat {
        switch format {
        case .fix:
            // Rounded to the decimal places of FIX even where the display has gone over to
            // scientific notation: a large number is left alone, and a small one becomes zero.
            return value.rounded(decimalPlaces: places)
        case .sci, .eng:
            return value.rounded(significantDigits: places + 1)
        }
    }

    /// One arithmetic operation in exact decimal.
    private func arithmeticResult(
        _ operation: Arithmetic, _ a: DecimalFloat, _ b: DecimalFloat
    ) throws -> (value: DecimalFloat, overflow: Bool) {
        switch operation {
        case .add: return DecimalFloat.add(a, b)
        case .subtract: return DecimalFloat.subtract(a, b)
        case .multiply: return DecimalFloat.multiply(a, b)
        case .divide:
            guard let result = DecimalFloat.divide(a, b) else { throw Self.math }
            return result
        }
    }

    mutating func combine(_ operation: Arithmetic, _ a: DecimalFloat, _ b: DecimalFloat) throws -> DecimalFloat {
        checked(try arithmeticResult(operation, a, b))
    }

    /// Stores a pair of results in X and Y.
    private mutating func setPair(_ first: DecimalFloat, _ second: DecimalFloat) {
        lastX = x
        x = first
        y = second
    }

    // MARK: - Statistics

    private func statistic(_ index: Int) throws -> DecimalFloat {
        try checkRegister(5)
        return registers[index]
    }

    /// The sums in R0 to R5 and the combinations of them the formulas use.
    /// They are worked out to thirteen digits from the ten-digit sums.
    private func sums() throws -> (n: Extended, sumX: Extended, sumY: Extended, m: Extended, nn: Extended, p: Extended) {
        let n = Extended(try statistic(0)), sumX = Extended(try statistic(1)), sumX2 = Extended(try statistic(2))
        let sumY = Extended(try statistic(3)), sumY2 = Extended(try statistic(4)), sumXY = Extended(try statistic(5))
        return (n, sumX, sumY, n * sumX2 - sumX * sumX, n * sumY2 - sumY * sumY, n * sumXY - sumX * sumY)
    }

    /// Σ+ and Σ−: adds the point in X and Y to the sums, or takes it out, and shows n.
    private mutating func accumulate(removing: Bool) throws {
        try checkRegister(5)
        // Each product goes into its sum with thirteen digits, and the sum is then rounded to ten.
        let ea = Extended(x), eb = Extended(y)
        let terms: [Extended] = [Extended(.one), ea, ea * ea, eb, eb * eb, ea * eb]
        for (offset, term) in terms.enumerated() {
            let current = Extended(registers[offset])
            registers[offset] = (removing ? current - term : current + term).result.value
        }
        lastX = x
        x = registers[0]
        liftEnabled = false
    }

    /// Two results placed in X and Y, lifting the stack for each as stack lift allows.
    private mutating func pushPair(x first: DecimalFloat, y second: DecimalFloat) {
        push(second)
        liftEnabled = true
        push(first)
    }

    // MARK: - Flags

    private func checkFlag(_ flag: Int) throws {
        guard flag < flags.count else { throw CalcError(code: 6) }
    }

    // MARK: - Storage registers

    /// Error 3 if the storage register has been taken for program lines.
    func checkRegister(_ index: Int) throws {
        guard index >= 0, index <= highestRegister else { throw CalcError(code: 3) }
    }

    /// The Index register's own number among the registers it can point to.
    private static let indexItself = 20

    /// Where an instruction's register is: 0 to 19 for a storage register, 20 for the Index register.
    private func locate(_ register: Register) throws -> Int {
        switch register {
        case .direct(let number):
            try checkRegister(number)
            return number
        case .index:
            return Self.indexItself
        case .indirect:
            guard let number = indexRegister.integerMagnitude else { throw CalcError(code: 3) }
            if number == Self.indexItself { return number }
            try checkRegister(number)
            guard number < registers.count else { throw CalcError(code: 3) }
            return number
        }
    }

    private func read(_ index: Int) -> DecimalFloat {
        index == Self.indexItself ? indexRegister : registers[index]
    }

    private mutating func write(_ index: Int, _ value: DecimalFloat) {
        if index == Self.indexItself {
            indexRegister = value
        } else {
            registers[index] = value
        }
    }

    /// DSE and ISG: steps the counter nnnnn.xxxyy in the Index register by yy and reports
    /// whether the loop is over.
    private mutating func count(by direction: Int) -> Bool {
        let control = indexRegister
        // The fraction keeps nine decimal places, cut off and not rounded.
        var fraction = control.magnitude.fractionalPart
        if fraction.exponent < 0 {
            let unit = -fraction.exponent >= 10 ? 0 : UInt64(DecimalFloat.pow10(-fraction.exponent))
            let kept = unit == 0 ? 0 : fraction.mantissa / unit * unit
            fraction = kept == 0 ? .zero : DecimalFloat(mantissa: kept, exponent: fraction.exponent)
        }
        let digits = (fraction.dd * DD(100_000)).truncated.hi
        let goal = Int(digits) / 100
        let stepSize = Int(digits) % 100 == 0 ? 1 : Int(digits) % 100
        // A number too large to count with is left as it is, and tested as it stands.
        guard let counter = control.integerValue else { return direction > 0 ? !control.negative : control.negative }
        let next = counter + direction * stepSize
        let whole = DecimalFloat(next)
        indexRegister = next < 0 ? DecimalFloat.subtract(whole, fraction).value : DecimalFloat.add(whole, fraction).value
        return direction > 0 ? next > goal : next <= goal
    }
}
