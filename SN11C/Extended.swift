// -----------------------------------------------------------------------------
// Copyright © 2026 GigaRip LLC.
//
// Licensed under the MIT License or the Apache License, Version 2.0, at your
// option. See LICENSE-MIT and LICENSE-APACHE in the repository root.
//
// SPDX-License-Identifier: MIT OR Apache-2.0
// -----------------------------------------------------------------------------


import Foundation

/// A number as the HP-11C holds it part-way through a calculation: thirteen digits,
/// with whatever falls off the end dropped, not rounded. Answers are rounded to ten
/// digits only when they are stored.
struct Extended: Codable, Equatable {
    var negative = false
    /// Zero, or thirteen digits in 1_000_000_000_000...9_999_999_999_999.
    var mantissa: UInt64 = 0
    /// Power of ten of the leading mantissa digit.
    var exponent = 0

    static let zero = Extended()
    private static let low: UInt64 = 1_000_000_000_000
    private static let high: UInt64 = 10_000_000_000_000

    init() {}

    init(_ value: DecimalFloat) {
        negative = value.negative
        mantissa = value.mantissa * 1000
        exponent = value.exponent
    }

    var isZero: Bool { mantissa == 0 }

    var negated: Extended {
        var result = self
        if !isZero { result.negative.toggle() }
        return result
    }

    /// Rounded to the ten digits of a stored number.
    var rounded: DecimalFloat {
        DecimalFloat.make(negative: negative, coefficient: UInt128(mantissa), scale: exponent - 12).value
    }

    /// Rounded to ten digits but kept as it is otherwise, with no limit on its size.
    var roundedToTen: Extended {
        var result = self
        result.mantissa = (mantissa + 500) / 1000 * 1000
        if result.mantissa >= Self.high {
            result.mantissa /= 10
            result.exponent += 1
        }
        return result
    }

    /// Rounded to ten digits, with whether that overflowed.
    var result: (value: DecimalFloat, overflow: Bool) {
        DecimalFloat.make(negative: negative, coefficient: UInt128(mantissa), scale: exponent - 12)
    }

    /// The square root, to thirteen digits, found a digit at a time as the original finds
    /// it, which is not always the root cut off at thirteen digits. The number must not be
    /// negative.
    ///
    /// The original's root goes wrong past the sizes it was written for, which the product
    /// under the correlation coefficient's root reaches: from an exponent of 250 up it comes
    /// out two hundred powers of ten too small, and below -250 three hundred too large.
    var squareRoot: Extended {
        if isZero { return .zero }
        var exponent = exponent
        if exponent >= 250 { exponent -= 400 } else if exponent < -250 { exponent += 600 }
        let even = exponent % 2 == 0
        // The trial value is subtracted from five times the number for as long as it fits,
        // growing by one in the digit being found each time.
        var rest = 5 * mantissa
        if even { rest /= 10 }
        var trial: UInt64 = 5 * Self.low / 10
        var unit = Self.low
        while true {
            while rest >= trial {
                rest -= trial
                trial += unit
            }
            rest *= 10
            if unit == 1 { break }
            // The trailing 5 of the trial value moves one place right, and is lost at the end.
            trial = trial / unit * unit + trial % unit / 10
            unit /= 10
        }
        var result = Extended()
        result.mantissa = trial
        result.exponent = (exponent - (even ? 0 : 1)) / 2
        return result
    }
}

extension Extended {
    static func + (a: Extended, b: Extended) -> Extended {
        if a.isZero { return b }
        if b.isZero { return a }
        let aIsLarger = a.exponent != b.exponent ? a.exponent > b.exponent : a.mantissa >= b.mantissa
        let (large, small) = aIsLarger ? (a, b) : (b, a)
        let shift = large.exponent - small.exponent
        var result = Extended()
        result.negative = large.negative
        result.exponent = large.exponent
        if large.negative == small.negative {
            // The smaller number is shifted down to line up, losing digits.
            result.mantissa = large.mantissa + (shift < 13 ? small.mantissa / UInt64(DecimalFloat.pow10(shift)) : 0)
        } else if shift == 0 {
            result.mantissa = large.mantissa - small.mantissa
        } else {
            // The larger number gains a fourteenth digit, and the smaller one is rounded
            // away from zero as it is shifted down.
            let divisor = UInt64(DecimalFloat.pow10(min(shift - 1, 13)))
            let taken = shift - 1 < 13 ? (small.mantissa + divisor - 1) / divisor : 0
            result.mantissa = large.mantissa * 10 - taken
            result.exponent -= 1
        }
        if result.mantissa == 0 { return .zero }
        while result.mantissa >= high {
            result.mantissa /= 10
            result.exponent += 1
        }
        while result.mantissa < low {
            result.mantissa *= 10
            result.exponent -= 1
        }
        return result
    }

    static func - (a: Extended, b: Extended) -> Extended { a + b.negated }

    /// The machine multiplies one digit of `b` at a time, from the last, dropping a digit
    /// of the running total at every step, so the last digit can depend on the order.
    static func * (a: Extended, b: Extended) -> Extended {
        if a.isZero || b.isZero { return .zero }
        var result = Extended()
        result.negative = a.negative != b.negative
        result.exponent = a.exponent + b.exponent
        var total: UInt64 = 0
        var multiplier = b.mantissa
        for _ in 0..<13 {
            total = total / 10 + a.mantissa * (multiplier % 10)
            multiplier /= 10
        }
        if total >= high {
            total /= 10
            result.exponent += 1
        }
        result.mantissa = total
        return result
    }

    /// The divisor must not be zero.
    static func / (a: Extended, b: Extended) -> Extended {
        if a.isZero { return .zero }
        var result = Extended()
        result.negative = a.negative != b.negative
        result.exponent = a.exponent - b.exponent
        let quotient = UInt128(a.mantissa) * DecimalFloat.pow10(13) / UInt128(b.mantissa)
        if quotient >= UInt128(high) {
            result.mantissa = UInt64(quotient / 10)
        } else {
            result.mantissa = UInt64(quotient)
            result.exponent -= 1
        }
        return result
    }
}
