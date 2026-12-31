// -----------------------------------------------------------------------------
// Copyright © 2026 GigaRip LLC.
//
// Licensed under the MIT License or the Apache License, Version 2.0, at your
// option. See LICENSE-MIT and LICENSE-APACHE in the repository root.
//
// SPDX-License-Identifier: MIT OR Apache-2.0
// -----------------------------------------------------------------------------

import Foundation
import Testing
@testable import SN11C

/// Drives the calculator by key names, as the manual's examples are written.
///
/// Shifted functions are written as the shift followed by the key's primary legend, so
/// `g sqrt` is x². A run of digits, such as `123.4`, is keyed one key at a time. `A` to
/// `E` are the top row's first five keys.
struct Machine {
    var calculator = Calculator()

    private static let names: [String: Key] = [
        "0": .d0, "1": .d1, "2": .d2, "3": .d3, "4": .d4, "5": .d5, "6": .d6, "7": .d7, "8": .d8, "9": .d9,
        ".": .dot, "ENTER": .enter, "+": .add, "-": .subtract, "*": .multiply, "/": .divide,
        "f": .shiftF, "g": .shiftG, "STO": .sto, "RCL": .rcl, "CHS": .chs, "EEX": .eex,
        "sqrt": .sqrt, "ex": .ex, "10x": .tenx, "yx": .yx, "1/x": .inv, "SST": .sst, "GTO": .gto,
        "SIN": .sin, "COS": .cos, "TAN": .tan, "R/S": .rs, "GSB": .gsb, "Rdn": .rollDown, "x<>y": .swap,
        "bsp": .bsp, "S+": .sigmaPlus, "ON": .on,
        "A": .sqrt, "B": .ex, "C": .tenx, "D": .yx, "E": .inv,
    ]

    /// A name that is not a key is recorded as a failure of the running test and left out,
    /// so a mistyped key shows up as a named failure and the other tests still run.
    static func keys(_ text: String) -> [Key] {
        text.split(separator: " ").flatMap { token -> [Key] in
            if let key = names[String(token)] { return [key] }
            let digits = token.compactMap { names[String($0)] }
            guard digits.count == token.count else {
                Issue.record("\"\(token)\" in \"\(text)\" is not a key name.")
                return []
            }
            return digits
        }
    }

    /// Presses the keys, running any program they start to its end, and returns the display.
    @discardableResult
    mutating func press(_ text: String) -> String {
        for key in Self.keys(text) {
            calculator.press(key)
            finish()
        }
        return display
    }

    mutating func finish() {
        var steps = 0
        while calculator.running || calculator.pausing, steps < 2_000_000 {
            if calculator.pausing {
                calculator.pausing = false
                calculator.running = true
            }
            calculator.step()
            steps += 1
        }
    }

    /// What the display shows while the last of the keys is held down.
    mutating func hold(_ text: String) -> String {
        let keys = Self.keys(text)
        guard let last = keys.last else { return display }
        for key in keys.dropLast() { calculator.press(key) }
        calculator.keyDown(last)
        let shown = display
        calculator.keyUp()
        finish()
        return shown
    }

    var display: String { calculator.lcd.text }
}

@Suite struct ArithmeticTests {
    @Test func stackArithmetic() {
        var m = Machine()
        #expect(m.press("1 ENTER 2 +") == "3.0000")
        #expect(m.press("9 ENTER 17 + 4 - 4 /") == "5.5000")
        #expect(m.press("2 sqrt") == "1.4142")
        #expect(m.press("g ENTER") == "2.0000")
        #expect(m.press("1 ENTER 2 ENTER 3 ENTER 4 Rdn") == "3.0000")
        #expect(m.press("g Rdn x<>y") == "3.0000")
    }

    @Test func numberFunctions() {
        var m = Machine()
        #expect(m.press("8 f 0") == "40,320.0000")
        #expect(m.press("4.5 f 0") == "52.3428")
        #expect(m.press("200 ENTER 25 g yx") == "50.0000")
        #expect(m.press("15.76 ENTER 14.12 g 1/x") == "-10.4061")
        #expect(m.press("52 ENTER 4 g 1") == "270,725.0000")
        #expect(m.press("52 ENTER 4 f 1") == "6,497,400.000")
        #expect(m.press("123.4567 g STO") == "123.0000")
        #expect(m.press("123.4567 f STO") == "0.4567")
        #expect(m.press("12.3 CHS g CHS") == "12.3000")
        #expect(m.press("f 7 2 1.2351 g x<>y f 7 4") == "1.2400")
    }

    @Test func timeAndAngleConversions() {
        var m = Machine()
        #expect(m.press("1.3 g 2") == "1.5000")
        #expect(m.press("f 2") == "1.3000")
        #expect(m.press("5 ENTER 30 f EEX") == "29.8858")
        #expect(m.press("g EEX") == "30.0000")
        #expect(m.press("180 f 3") == "3.1416")
        #expect(m.press("g 3") == "180.0000")
    }

    @Test func trigonometry() {
        var m = Machine()
        #expect(m.press("45 SIN") == "0.7071")
        #expect(m.press("30 SIN") == "0.5000")
        #expect(m.press("g SIN") == "30.0000")
        #expect(m.press("90 COS") == "0.0000")
        #expect(m.press("180 SIN") == "0.0000")
        // Radians reduce by the calculator's own 13-digit π.
        m.press("g 8")
        #expect(m.calculator.lcd.rad)
        #expect(m.press("f CHS SIN") == "-4.1000  -10")
        m.press("g 9")
        #expect(m.calculator.lcd.grad)
        #expect(m.press("100 SIN") == "1.0000")
        m.press("g 7")
        #expect(m.press("1 f GTO SIN") == "1.1752")
        #expect(m.press("g GTO SIN") == "1.0000")
    }

    @Test func logarithmsAndPowers() {
        var m = Machine()
        #expect(m.press("1 ex") == "2.7183")
        #expect(m.press("g ex") == "1.0000")
        #expect(m.press("3 10x") == "1,000.0000")
        #expect(m.press("g 10x") == "3.0000")
        #expect(m.press("2 ENTER 10 yx") == "1,024.0000")
        #expect(m.press("2 CHS ENTER 3 yx") == "-8.0000")
        #expect(m.press("4 1/x") == "0.2500")
        #expect(m.press("12 g sqrt") == "144.0000")
    }

    @Test func errors() {
        var m = Machine()
        #expect(m.press("1 ENTER 0 /") == "Error 0")
        // Any key clears the message and leaves the stack as it was.
        #expect(m.press("bsp") == "0.0000")
        #expect(m.press("1 CHS sqrt") == "Error 0")
        m.press("bsp")
        #expect(m.press("STO 2 5") == "5")
        // CHS does nothing to a zero being keyed in.
        #expect(m.press("RCL 7 0 CHS") == "0")
    }

    @Test func overflowShowsTheLargestNumber() {
        var m = Machine()
        #expect(m.press("1 EEX 99 ENTER 10 *") == "9.999999 99")
        #expect(m.press("CHS 10 *") == "-9.999999 99")
        // The next key acts as usual: nothing blinks and nothing needs clearing.
        #expect(m.press("2 /") == "-5.0000   99")
    }

    @Test func aNumberKeyedInTooSmallIsZero() {
        var m = Machine()
        #expect(m.press(".017 EEX 99 CHS") == "0.0000")
        #expect(m.press("5 ENTER") == "5.0000")
    }

    @Test func functionsGiveTheFirmwaresLastDigits() {
        var m = Machine()
        // The real machine works to thirteen digits, and is now and then one out in the tenth.
        #expect(m.press("f 7 9 g 8 .71 g COS") == "0.781298118")
        m.press("f bsp")
        #expect(m.calculator.x == DecimalFloat(mantissa: 7_812_981_175, exponent: -1))
        #expect(m.press("g 7 78.570766 TAN") == "4.946420426")
        // A third of an hour is twenty minutes, not nineteen minutes and sixty seconds.
        #expect(m.press("f 7 4 3 1/x f 2") == "0.2000")
    }
}

@Suite struct DisplayTests {
    @Test func formats() {
        var m = Machine()
        #expect(m.press("123.4567895 f 7 4") == "123.4568")
        #expect(m.press("f 8 2") == "1.23     02")
        #expect(m.press("f 9 2") == "123.     00")
        #expect(m.press("f 8 8") == "1.234567 02")
        #expect(m.press("f 7 9") == "123.4567895")
        #expect(m.press("f 7 4 1 ENTER 3 /") == "0.3333")
        #expect(m.press("12345 f 9 3") == "12.35    03")
    }

    @Test func digitEntry() {
        var m = Machine()
        #expect(m.press("1234567") == "1,234,567")
        #expect(m.press("bsp bsp") == "12,345")
        #expect(m.press("CHS") == "-12,345")
        #expect(m.press(". 5") == "-12,345.5")
        #expect(m.press("ENTER") == "-12,345.5000")
        #expect(m.press("EEX 5 CHS") == "1      -05")
        #expect(m.press("ENTER") == "1.0000  -05")
    }

    @Test func mantissaAndMemory() {
        var m = Machine()
        #expect(m.hold("f CHS f bsp") == "3141592654")
        #expect(m.display == "3.1416")
        #expect(m.hold("g RCL") == "P-63  r- .9")
    }

    @Test func prefixAnnunciators() {
        var m = Machine()
        m.press("f")
        #expect(m.calculator.lcd.f)
        m.press("g")
        #expect(m.calculator.lcd.g && !m.calculator.lcd.f)
        m.press("f RCL")
        #expect(m.calculator.lcd.user)
    }

    @Test func pointAndCommaExchange() {
        var m = Machine()
        m.press("1234.5 ENTER")
        m.calculator.keyDown(.on)
        m.calculator.keyUp()
        m.calculator.keyDown(.on)
        m.calculator.keyDown(.dot)
        m.calculator.keyUp()
        #expect(m.display == "1.234,5000")
    }

    @Test func resettingContinuousMemory() {
        var m = Machine()
        m.press("5 STO 1 ON")
        m.calculator.keyDown(.on)
        m.calculator.keyDown(.subtract)
        m.calculator.keyUp()
        #expect(m.display == "Pr Error")
        #expect(m.press("bsp") == "0.0000")
        #expect(m.press("RCL 1") == "0.0000")
    }
}

@Suite struct StorageTests {
    @Test func registersAndArithmetic() {
        var m = Machine()
        #expect(m.press("5 STO 1 3 STO + 1 RCL 1") == "8.0000")
        #expect(m.press("7 STO . 5 RCL . 5") == "7.0000")
        #expect(m.press("2 STO / 1 RCL 1") == "4.0000")
        #expect(m.press("3 STO * 1 1 STO - 1 RCL 1") == "11.0000")
    }

    @Test func arithmeticThatOverflowsARegisterIsAnError() {
        var m = Machine()
        #expect(m.press("9 EEX 99 STO 1 STO + 1") == "Error 1")
        // The register keeps the number it had.
        #expect(m.press("bsp RCL 1") == "9.0000   99")
    }

    @Test func indexRegister() {
        var m = Machine()
        m.press("7 STO TAN 42 STO COS")
        #expect(m.press("RCL 7") == "42.0000")
        #expect(m.press("RCL TAN") == "7.0000")
        #expect(m.press("1 STO + COS RCL COS") == "43.0000")
        // x≷I and x≷(i).
        #expect(m.press("99 f 4") == "7.0000")
        #expect(m.press("RCL TAN") == "99.0000")
        #expect(m.press("RCL COS") == "Error 3")
        #expect(m.press("bsp 7 STO TAN 5 f SIN") == "43.0000")
        #expect(m.press("RCL 7") == "5.0000")
        // R.0 to R.9 are 10 to 19, and 20 is the Index register itself.
        #expect(m.press("15 STO TAN 8 STO COS RCL . 5") == "8.0000")
        #expect(m.press("20 STO TAN 6 STO COS RCL TAN") == "6.0000")
    }

    @Test func programsTakeRegistersFromTheTop() {
        var m = Machine()
        m.press("9 STO . 9 8 STO . 8 g R/S")
        for _ in 0..<63 { m.press("1") }
        #expect(m.hold("g RCL") == "P-00  r- .9")
        m.press("1")
        #expect(m.hold("g RCL") == "P-06  r- .8")
        m.press("g R/S")
        #expect(m.press("RCL . 8") == "8.0000")
        #expect(m.press("RCL . 9") == "Error 3")
    }

    @Test func statistics() {
        var m = Machine()
        m.press("f GSB")
        #expect(m.press("4.63 ENTER 0 S+ 4.78 ENTER 20 S+ 6.61 ENTER 40 S+ 7.21 ENTER 60 S+ 7.78 ENTER 80 S+") == "5.0000")
        #expect(m.press("g 0") == "40.0000")
        #expect(m.press("x<>y") == "6.2020")
        #expect(m.press("g .") == "31.6228")
        #expect(m.press("f S+") == "4.4560")
        #expect(m.press("x<>y") == "0.0437")
        #expect(m.press("70 f .") == "7.5115")
        #expect(m.press("x<>y") == "0.9661")
        #expect(m.press("RCL S+") == "200.0000")
        // The sums are in R0 to R5.
        #expect(m.press("RCL 0") == "5.0000")
        #expect(m.press("RCL 2") == "12,000.0000")
        #expect(m.press("7.78 ENTER 80 g S+") == "4.0000")
        #expect(m.press("f GSB g 0") == "Error 2")
    }

    @Test func statisticsUseThirteenDigits() {
        var m = Machine()
        // One point gives a regression line only because of rounding in the sums.
        m.press("f GSB 2 ENTER 745.5256 S+")
        #expect(m.press("f S+") == "2.0000")
    }

    @Test func aFailedRegressionLeavesTheSlopeInTheStack() {
        var m = Machine()
        // Taking a second point out leaves n at zero with sums that are not.
        m.press("f GSB 3 ENTER 7 S+ 1 ENTER 9 g S+")
        #expect(m.press("f S+") == "Error 2")
        #expect(m.press("bsp x<>y") == "-1.0000")
    }

    @Test func theStatisticsDivideInTheOriginalsOrder() {
        var m = Machine()
        // Sums on which dividing by n and n - 1 in turn, and not by their product, shows in
        // the last digit of the standard deviation of y.
        m.press("4 STO 0 35801.00607 CHS STO 1 1.283216425 EEX 9 STO 2")
        m.press("7617.49838 CHS STO 3 1.041954917 EEX 10 STO 4 2.720196419 EEX 9 STO 5")
        m.press("g . x<>y")
        #expect(m.hold("f bsp") == "5889267809")
        // And on which the intercept is divided by M and then by n.
        m.press("4 STO 0 16139.35952 STO 1 1.319401614 EEX 8 STO 2")
        m.press("4.560048367 EEX 8 STO 3 2.079386318 EEX 17 STO 4 3.239649079 EEX 12 STO 5")
        m.press("f S+")
        #expect(m.hold("f bsp") == "2948009520")
    }

    @Test func theCorrelationCoefficientUsesTheOriginalsSquareRoot() {
        var m = Machine()
        // The original's root of M times N is one off the true root in its last digit here,
        // which shows in the last digit of r.
        m.press("4 STO 0 6.975844011 EEX 8 STO 1 4.865232708 EEX 17 STO 2")
        m.press("8518707.386 STO 3 7.256717634 EEX 13 STO 4 5.941853214 EEX 15 STO 5")
        m.press("7 f . x<>y")
        #expect(m.hold("f bsp") == "9999999951")
    }

    @Test func theRootOfAVeryLargeProductComesOutSmall() {
        var m = Machine()
        // Two points near the top of the range. The product under the correlation
        // coefficient's square root passes 10 to the 250th, where the original's root comes
        // out two hundred powers of ten too small, so r overflows where it should be -1.
        m.press("f GSB 1 EEX 60 ENTER 1 EEX 65 S+ 2 EEX 60 ENTER 3 EEX 65 S+ 1 f .")
        #expect(m.press("x<>y") == "-9.999999 99")
    }

    @Test func randomNumbers() {
        var m = Machine()
        m.press(".5 STO f ENTER")
        #expect(m.press("f ENTER") == "0.6018")
        #expect(m.press("f ENTER") == "0.2365")
        m.press(".5 STO ENTER")
        #expect(m.press("f ENTER") == "0.6018")
    }

    @Test func flagsZeroAndOneOnly() {
        var m = Machine()
        #expect(m.press("g 4 2") == "Error 6")
        #expect(m.press("bsp g 4 1 g 6 1") == "0.0000")
    }

    @Test func prefixKeys() {
        var m = Machine()
        // STO f 4 is f 4, the exchange with the Index register, and not STO 4.
        m.press("7 STO TAN 9")
        #expect(m.press("STO f 4") == "7.0000")
        #expect(m.press("RCL 4") == "0.0000")
    }

    @Test func continuousMemorySurvivesEncoding() throws {
        var m = Machine()
        m.press("g R/S f SST A 2 * g GSB g R/S 5 STO 3 2 ENTER 2 STO TAN g 8 f 8 3 g 4 1 f RCL")
        let data = try JSONEncoder().encode(m.calculator)
        let restored = try JSONDecoder().decode(Calculator.self, from: data)
        #expect(restored == m.calculator)
    }
}

@Suite struct ProgramTests {
    @Test func hornerExample() {
        var m = Machine()
        m.press("g R/S f Rdn f SST A STO 0 5 * 2 + RCL 0 * RCL 0 * RCL 0 * g GSB g R/S")
        #expect(m.press("7 f A") == "12,691.0000")
        #expect(m.press("2 GSB A") == "96.0000")
    }

    @Test func lineDisplay() {
        var m = Machine()
        m.press("g R/S f Rdn")
        #expect(m.calculator.lcd.prgm)
        #expect(m.display == "000-")
        #expect(m.press("f SST A") == "001-42,21,11")
        #expect(m.press("STO 0") == "002-  44 0")
        #expect(m.press("5") == "003-     5")
        #expect(m.press("STO + 1") == "004-44,40, 1")
        #expect(m.press("g GSB") == "005- 43 32")
        #expect(m.press("STO . 3") == "006-  44 .3")
        #expect(m.press("GTO TAN") == "007- 22 25")
        #expect(m.press("f /") == "008- 42 10")
        #expect(m.press("f 8 9") == "009-42, 8, 7")
        // ← deletes the line on display.
        #expect(m.press("bsp") == "008- 42 10")
        #expect(m.press("g SST") == "007- 22 25")
        #expect(m.press("GTO . 002") == "002-  44 0")
        #expect(m.press("GTO . 009") == "Error 4")
        #expect(m.press("bsp g R/S") == "0.0000")
    }

    @Test func memoryUse() {
        var m = Machine()
        m.press("g R/S f SST A 1 2 3 4 5 6 g R/S")
        #expect(m.hold("g RCL") == "P-56  r- .9")
        m.press("g R/S f Rdn g R/S")
        #expect(m.hold("g RCL") == "P-63  r- .9")
    }

    @Test func memoryHolds203Lines() {
        var m = Machine()
        m.press("g R/S")
        for _ in 0..<203 { m.press("1") }
        #expect(m.display == "203-     1")
        #expect(m.press("1") == "Error 4")
        #expect(m.press("bsp") == "203-     1")
    }

    @Test func loopWithDSE() {
        var m = Machine()
        m.press("g R/S f SST A STO TAN 0 f SST 1 RCL TAN g STO + f 5 GTO 1 g GSB g R/S")
        #expect(m.press("5 f A") == "15.0000")
        #expect(m.press("100 f A") == "5,050.0000")
    }

    @Test func loopWithISG() {
        var m = Machine()
        // Counts from 1 to 9 in steps of 2 and adds the counter values: 1 + 3 + 5 + 7 + 9.
        m.press("g R/S f SST B 1.00902 STO TAN 0 f SST 2 RCL TAN g STO + f 6 GTO 2 g GSB g R/S")
        #expect(m.press("f B") == "25.0000")
    }

    @Test func flagsAndConditionals() {
        var m = Machine()
        m.press("g R/S f SST C g 6 1 9 8 g GSB f SST D g + 1 2 g GSB f SST E f / 1 2 g GSB g R/S")
        #expect(m.press("f C") == "8.0000")
        #expect(m.press("g 4 1 f C") == "98.0000")
        #expect(m.press("g 5 1 f C") == "8.0000")
        #expect(m.press("0 f D") == "12.0000")
        #expect(m.press("5 f D") == "2.0000")
        // x≤y: 3 is not more than 4.
        #expect(m.press("4 ENTER 3 f E") == "12.0000")
        #expect(m.press("3 ENTER 4 f E") == "2.0000")
    }

    @Test func subroutinesNestFourDeep() {
        var m = Machine()
        m.press("g R/S f SST 0 1 + GSB 0 g GSB g R/S")
        #expect(m.press("0 GSB 0") == "Error 5")
        // Four returns were pending when the fifth GSB failed.
        #expect(m.press("bsp") == "5.0000")
    }

    @Test func indirectBranching() {
        var m = Machine()
        m.press("g R/S f SST 2 7 7 g GSB f SST B 8 8 g GSB g R/S")
        #expect(m.press("2 STO TAN GSB TAN") == "77.0000")
        // 10 to 14 stand for A to E.
        #expect(m.press("11 STO TAN GSB TAN") == "88.0000")
        #expect(m.press("3 STO TAN GSB TAN") == "Error 4")
        // A negative number is a line number.
        #expect(m.press("bsp 6 CHS STO TAN GSB TAN") == "88.0000")
    }

    @Test func missingLabel() {
        var m = Machine()
        #expect(m.press("GSB 5") == "Error 4")
        #expect(m.press("bsp f A") == "Error 4")
    }

    @Test func singleStepping() {
        var m = Machine()
        m.press("g R/S f SST A 2 * g GSB g R/S 4 GTO A")
        #expect(m.hold("SST") == "001-42,21,11")
        #expect(m.hold("SST") == "002-     2")
        #expect(m.display == "2")
        #expect(m.hold("SST") == "003-    20")
        #expect(m.display == "8.0000")
    }

    @Test func userModeSwapsTheLetterKeys() {
        var m = Machine()
        m.press("g R/S f SST A 2 * g GSB g R/S f RCL")
        #expect(m.press("21 A") == "42.0000")
        #expect(m.press("16 f A") == "4.0000")
        m.press("f RCL")
        #expect(m.press("16 A") == "4.0000")
    }

    @Test func pauseShowsXAndCarriesOn() {
        var m = Machine()
        m.press("g R/S f SST A 1 f R/S 2 g GSB g R/S")
        #expect(m.press("f A") == "2.0000")
        #expect(m.press("x<>y") == "1.0000")
    }

    @Test func overflowHaltsAProgram() {
        var m = Machine()
        m.press("g R/S f SST A 1 EEX 9 9 ENTER * 5 g GSB g R/S")
        #expect(m.press("f A") == "9.999999 99")
        // It stopped on the line that overflowed.
        #expect(m.press("g R/S") == "007-    20")
    }

    @Test func aKeyPressedInTheMiddleOfANumberLetsItFinish() {
        var m = Machine()
        // LBL A, 1, 2, ENTER, 3, RTN.
        m.press("g R/S f SST A 1 2 ENTER 3 g GSB g R/S")
        m.calculator.press(.gsb)
        m.calculator.press(.sqrt)
        while !m.calculator.entering { m.calculator.step() }
        // The program has keyed in the 1. The 2 and the ENTER that ends the number run
        // before it stops, so it stops on line 005.
        m.calculator.press(.rs)
        #expect(!m.calculator.running)
        #expect(m.display == "12.0000")
        #expect(m.calculator.pc == 5)
        #expect(m.press("R/S") == "3.0000")
        #expect(m.press("x<>y") == "12.0000")
    }

    @Test func aFailedTestAtTheKeyboardSkipsALine() {
        var m = Machine()
        m.press("g R/S 1 2 3 4 5 g R/S GTO . 003")
        // x = y is false, so the program moves on a line, as it would in a program.
        m.press("1 ENTER 2 f +")
        #expect(m.press("g R/S") == "004-     4")
        // From the last line it stops at the end of memory, and from there goes to line 001.
        m.press("g R/S GTO . 005 1 ENTER 2 f +")
        #expect(m.press("g R/S") == "000-")
        m.press("g R/S 1 ENTER 2 f +")
        #expect(m.press("g R/S") == "001-     1")
        // A test that holds moves nothing, and neither does DSE while the loop goes on.
        m.press("g R/S GTO . 002 2 ENTER f + 5 STO TAN f 5")
        #expect(m.press("g R/S") == "002-     2")
    }

    @Test func aSkipOnTheLastLineCarriesOnFromTheTop() {
        var m = Machine()
        // 1, +, R/S, and x = 0 on the last line.
        m.press("g R/S 1 + R/S g + g R/S GTO . 000")
        #expect(m.press("0 R/S") == "1.0000")
        // The test fails, so the end of memory is passed over and line 001 is next.
        #expect(m.press("R/S") == "2.0000")
    }

    @Test func loopCountersKeepNineDecimalPlaces() {
        var m = Machine()
        // The fraction is cut off after nine places, not rounded, when the count goes back.
        m.press("6.7829692 EEX 5 CHS STO TAN f 6 RCL TAN")
        #expect(m.hold("f bsp") == "6000067829")
    }

    @Test func editingAProgramDropsPendingReturns() {
        var m = Machine()
        m.press("g R/S f SST A GSB B 5 g GSB f SST B R/S 7 g GSB g R/S")
        m.press("f A")
        #expect(m.calculator.returnStack.count == 1)
        m.press("g R/S 9 g R/S")
        #expect(m.calculator.returnStack.isEmpty)
        // The 9 went in after the 7 and is the line run next. The subroutine's RTN then ends
        // the program where it would have gone back to the 5.
        #expect(m.press("R/S") == "9.0000")
    }

    @Test func aNumberKeyedInTooLargeDoesNotHaltAProgram() {
        var m = Machine()
        m.press("g R/S f SST A 8 9 2 EEX 9 9 ENTER 5 + 7 g GSB g R/S")
        #expect(m.press("f A") == "7.0000")
        #expect(m.press("x<>y") == "9.999999 99")
    }

    @Test func steppedDigitLinesMakeOneNumber() {
        var m = Machine()
        m.press("g R/S 1 2 ENTER 3 4 g R/S GTO . 000")
        #expect(m.press("SST SST") == "12")
        #expect(m.press("SST SST SST") == "34")
        // A number keyed in by hand is carried on by a stepped digit line too.
        #expect(m.press("GTO . 004 7 SST SST") == "734")
    }

    @Test func steppingPastTheLastLineGoesToLineZero() {
        var m = Machine()
        m.press("g R/S 1 2 ENTER 3 4 g R/S GTO . 000")
        m.press("SST SST SST SST SST")
        #expect(m.calculator.pc == 0)
        // The next step starts a new number on line 001.
        #expect(m.press("SST") == "1")
        #expect(m.press("x<>y") == "34.0000")
    }

    @Test func runningFromTheLastSteppedLineStartsAtTheTop() {
        var m = Machine()
        // Leaving Program mode, the calculator is on the last line, 005.
        m.press("g R/S 1 2 ENTER 3 4 g R/S")
        #expect(m.press("SST R/S") == "34.0000")
        #expect(m.press("Rdn Rdn") == "4.0000")
    }

    @Test func steppingOffTheEndOfASubroutineReturns() {
        var m = Machine()
        m.press("g R/S f SST A GSB B 5 g GSB f SST B 7 8 g R/S")
        #expect(m.press("GTO A SST SST SST SST SST") == "78")
        // The end of memory is the subroutine's RTN: the number ends and line 003 is next.
        #expect(m.press("SST") == "5")
        #expect(m.calculator.returnStack.isEmpty)
        #expect(m.press("x<>y") == "78.0000")
    }

    @Test func runStopAtLineZeroTakesAPendingReturn() {
        var m = Machine()
        m.press("g R/S f SST A GSB B 5 g GSB f SST B R/S 7 g GSB g R/S")
        m.press("f A")
        // Stopped on line 007 inside B. BST in Program mode walks back to line 000,
        // which keeps the return to line 003.
        m.press("g R/S g SST g SST g SST g SST g SST g SST g SST g R/S")
        #expect(m.calculator.pc == 0)
        #expect(m.press("R/S") == "5.0000")
        #expect(m.calculator.returnStack.isEmpty)
    }

    @Test func programModeGTODropsPendingReturns() {
        var m = Machine()
        m.press("g R/S f SST A GSB B 5 g GSB f SST B R/S 7 g GSB g R/S")
        m.press("f A g R/S GTO . 000 g R/S")
        #expect(m.calculator.returnStack.isEmpty)
    }

    @Test func aRunThatStopsPastTheLastLineIsAtLineZero() {
        var m = Machine()
        m.press("g R/S 7 g R/S")
        #expect(m.press("R/S") == "7.0000")
        #expect(m.calculator.pc == 0)
    }

    @Test func theEndOfMemoryEnablesStackLift() {
        var m = Machine()
        m.press("g R/S ENTER g R/S")
        // ENTER leaves lift disabled, and the end of memory, like RTN, enables it again.
        #expect(m.press("5 R/S 7 Rdn Rdn") == "5.0000")
    }

    @Test func clearProgramInRunModeEnablesStackLift() {
        var m = Machine()
        #expect(m.press("5 ENTER f Rdn 7 Rdn Rdn") == "5.0000")
    }

    @Test func keyboardGTODropsPendingReturns() {
        var m = Machine()
        m.press("g R/S f SST A GSB B 5 g GSB f SST B R/S 7 g GSB f SST C 9 g GSB g R/S")
        m.press("f A")
        // Stopped inside B with a return to A pending, which GTO throws away.
        #expect(m.press("GTO C R/S") == "9.0000")
        #expect(m.calculator.returnStack.isEmpty)
    }

    @Test func aSteppedPauseDoesNotRunOn() {
        var m = Machine()
        // 001 PSE, 002 1, 003 +. Stepping the pause leaves the program stopped on line 002.
        m.press("g R/S f R/S 1 + g R/S f Rdn")
        #expect(m.press("5 SST") == "5.0000")
        #expect(m.calculator.pc == 2)
        #expect(!m.calculator.pausing)
    }

    @Test func aCallTooDeepEnablesStackLift() {
        var m = Machine()
        // A calls itself after CLx, which disables stack lift, until the fifth call fails.
        m.press("g R/S f SST A g bsp GSB A g R/S")
        #expect(m.press("9 ENTER f A") == "Error 5")
        // The call that failed has enabled lift: the 7 pushes the cleared X up.
        #expect(m.press("bsp 7 x<>y") == "0.0000")
    }

    @Test func anOverflowingMeanHaltsAProgram() {
        var m = Machine()
        m.press("g R/S f SST A g 0 8 g R/S")
        // With n of 0.1, the mean of x is past the largest number.
        m.press(". 1 STO 0 5 EEX 99 STO 1")
        #expect(m.press("f A") == "9.999999 99")
        #expect(m.calculator.pc == 2)
    }

    @Test func anOverflowInYDoesNotHaltAProgram() {
        var m = Machine()
        m.press("g R/S f SST A g 0 8 g R/S")
        // Only the mean of y overflows, and that goes to Y.
        m.press(". 1 STO 0 1 STO 1 5 EEX 99 STO 3")
        #expect(m.press("f A") == "8.0000")
        #expect(m.press("Rdn Rdn") == "9.999999 99")
    }

    @Test func steppingPassesLineZeroOnAReturnToTheEndOfMemory() {
        var m = Machine()
        // 001 LBL A, 002 GSB 1, 003 5, 004 RTN, 005 LBL 2, 006 R/S, 007 LBL 1, 008 GSB 2. The
        // GSB on the last line leaves a return to the end of memory.
        m.press("g R/S f SST A GSB 1 5 g GSB f SST 2 R/S f SST 1 GSB 2 g R/S")
        // Stopped on line 007 inside 2. Two tests that fail skip to the end of memory.
        m.press("f A g bsp g / g /")
        #expect(m.calculator.returnStack == [3, 9])
        // The return on top is to the end of memory: SST shows line 000 and goes no further.
        #expect(m.hold("SST") == "000-")
        #expect(m.calculator.pc == 1)
        #expect(m.calculator.returnStack == [3])
        // Line 001 is next, with the other return still pending.
        #expect(m.hold("SST") == "001-42,21,11")
    }

    @Test func runningPassesLineZeroOnAReturnToTheEndOfMemory() {
        var m = Machine()
        // The same program.
        m.press("g R/S f SST A GSB 1 5 g GSB f SST 2 R/S f SST 1 GSB 2 g R/S")
        m.press("f A g bsp g / g /")
        // R/S carries on from line 001, and stops inside 2 again with one more return pending.
        #expect(m.hold("R/S") == "000-")
        #expect(m.calculator.pc == 7)
        #expect(m.calculator.returnStack == [3, 3, 9])
    }

    @Test func passingLineZeroEnablesStackLift() {
        var m = Machine()
        // The same program.
        m.press("g R/S f SST A GSB 1 5 g GSB f SST 2 R/S f SST 1 GSB 2 g R/S")
        m.press("f A g bsp g / g /")
        // ENTER leaves lift disabled, and passing line 000 enables it again.
        #expect(m.press("7 ENTER SST 4 x<>y") == "7.0000")
        #expect(m.press("Rdn Rdn") == "7.0000")
    }

    @Test func aSteppedReturnToTheEndOfMemoryReturnsAgain() {
        var m = Machine()
        // 001 LBL 2, 002 GSB C, 003 5, 004 RTN, 005 LBL 9, 006 R/S, 007 RTN, 008 LBL C, 009 GSB 9.
        m.press("g R/S f SST 2 GSB C 5 g GSB f SST 9 R/S g GSB f SST C GSB 9 g R/S")
        m.press("GSB 2")
        #expect(m.calculator.returnStack == [3, 10])
        // The RTN on line 007 returns to the end of memory, which returns again, to line 003.
        #expect(m.hold("SST") == "007- 43 32")
        #expect(m.calculator.pc == 3)
        #expect(m.calculator.returnStack.isEmpty)
        #expect(m.press("SST") == "5")
    }
}

/// Prefixes left half keyed in, and the key pressed next.
@Suite struct PrefixTests {
    @Test func backspaceAfterAPrefixClearsX() {
        var m = Machine()
        // ← after a prefix that does not take it clears X, even with a number being keyed in.
        #expect(m.press("9 ENTER 34 STO bsp") == "0.0000")
        // X was cleared, so the next number replaces it.
        #expect(m.press("5 x<>y") == "9.0000")
        #expect(m.press("34 f SST bsp") == "0.0000")
        #expect(m.press("34 f 7 bsp") == "0.0000")
        #expect(m.press("34 STO + bsp") == "0.0000")
        #expect(m.press("34 GTO . 0 bsp") == "0.0000")
    }

    @Test func backspaceWithoutAPrefixTakesBackADigit() {
        var m = Machine()
        #expect(m.press("34 bsp") == "3")
        // A prefix cancelled by another key it does not take leaves the number being keyed in.
        #expect(m.press("STO CHS") == "-3")
    }

    @Test func backspaceAfterAPrefixDeletesALineInProgramMode() {
        var m = Machine()
        #expect(m.press("g R/S 1 2 3 STO bsp") == "002-     2")
    }

    @Test func fIsUnnecessaryAfterHYP() {
        var m = Machine()
        // HYP takes COS and TAN by their own names, with or without an f before them.
        #expect(m.press("1 f GTO f COS") == "1.5431")
        #expect(m.press("1 f GTO f TAN") == "0.7616")
        #expect(m.press("1 g GTO f COS") == "0.0000")
        #expect(m.press(". 5 g GTO f TAN") == "0.5493")
    }

    @Test func fSINAfterHYPIsTheExchangeWithTheIndirectRegister() {
        var m = Machine()
        // SIN has a gold function of its own, x≷(i), which the f brings back.
        m.press("3 STO TAN 7 STO 3")
        #expect(m.press("1 f GTO f SIN") == "7.0000")
        #expect(m.press("RCL 3") == "1.0000")
    }
}

/// ON `×`, the self-test, which ends with everything on the glass lit.
struct SelfTestTests {
    /// Off, then ON held while `×` goes down, then both let go.
    private func selfTested(_ calc: inout Calculator) {
        calc.press(.on)
        calc.keyDown(.on)
        calc.keyDown(.multiply)
        calc.keyUp()
    }

    @Test func onWithMultiplyLightsEverything() {
        var calc = Calculator()
        selfTested(&calc)
        #expect(calc.lcd.text == "-8,8,8,8,8,8,8,8,8,8,")
        #expect(calc.lcd == .everythingLit)
        #expect(calc.lcd.begin && calc.lcd.dmy && calc.lcd.user && calc.lcd.prgm)
    }

    @Test func theNextKeyOnlyClearsIt() {
        var calc = Calculator()
        calc.press(.d7)
        calc.press(.enter)
        let before = calc.lcd
        selfTested(&calc)
        calc.press(.d5)
        #expect(calc.lcd == before)
        calc.press(.d5)
        #expect(calc.lcd != before)
    }

    @Test func onSwitchesOffFromIt() {
        var calc = Calculator()
        selfTested(&calc)
        calc.press(.on)
        #expect(!calc.isOn)
        calc.press(.on)
        #expect(calc.lcd != .everythingLit)
    }

    @Test func multiplyWithoutOnHeldIsOrdinary() {
        var calc = Calculator()
        calc.press(.on)
        calc.press(.on)
        calc.press(.multiply)
        #expect(calc.lcd != .everythingLit)
    }
}
