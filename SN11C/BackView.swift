// -----------------------------------------------------------------------------
// Copyright © 2026 GigaRip LLC.
//
// Licensed under the MIT License or the Apache License, Version 2.0, at your
// option. See LICENSE-MIT and LICENSE-APACHE in the repository root.
//
// SPDX-License-Identifier: MIT OR Apache-2.0
// -----------------------------------------------------------------------------

import SwiftUI

/// The underside of the calculator: the quick-reference label on the molded case, laid
/// out as the HP-11C's is. It has four unit conversions, the ISG and DSE loop counter,
/// the error numbers, where the statistics are kept, and what each two-number function
/// takes and gives. A credit stands where the real label has its notice of compliance.
struct BackView: View {
    /// The size the label is laid out at. It is scaled to whatever size the view is given.
    static let size = CGSize(width: 802, height: 562)
    private static let ink = Color(white: 0.86)
    private static let line: CGFloat = 1.5
    private static let bold = "Helvetica-Bold"
    private static let oblique = "Helvetica-BoldOblique"

    var body: some View {
        Canvas { context, size in
            context.scaleBy(x: size.width / Self.size.width, y: size.height / Self.size.height)
            drawCase(&context, Self.size)
            // The printing leaves more of the sticker bare above it than below, as the real one does.
            context.translateBy(x: 0, y: 8)
            drawBatteryDiagram(&context)
            drawConversions(&context)
            drawCounterBox(&context)
            drawErrorTable(&context)
            drawSumsTable(&context)
            drawFunctionTable(&context)
            drawCredit(&context)
        }
    }

    // MARK: Helpers

    private func text(
        _ context: inout GraphicsContext, _ string: String, at point: CGPoint, size: CGFloat = 11,
        anchor: UnitPoint = .center, color: Color = BackView.ink, font: String = "Helvetica-Bold"
    ) {
        context.draw(Text(string).font(.custom(font, size: size)).foregroundStyle(color), at: point, anchor: anchor)
    }

    private func stroke(_ context: inout GraphicsContext, _ path: Path, width: CGFloat = BackView.line) {
        context.stroke(path, with: .color(Self.ink), style: StrokeStyle(lineWidth: width, lineJoin: .miter))
    }

    private func lines(_ points: [CGPoint]) -> Path {
        var path = Path()
        path.addLines(points)
        return path
    }

    // MARK: Case

    /// The label's outline: one sticker, notched at the corners to clear the feet
    /// and stepped at the top left to clear the battery door.
    private static let sticker: Path = {
        let corners = [
            // Outer edges line up with the feet's outer edges; each notch clears its foot by 4 points.
            CGPoint(x: 10, y: 110), CGPoint(x: 210, y: 110), CGPoint(x: 210, y: 54), CGPoint(x: 714, y: 54),
            CGPoint(x: 714, y: 110), CGPoint(x: 792, y: 110), CGPoint(x: 792, y: 448), CGPoint(x: 714, y: 448),
            CGPoint(x: 714, y: 522), CGPoint(x: 88, y: 522), CGPoint(x: 88, y: 448), CGPoint(x: 10, y: 448),
        ]
        // Round every corner a little, as a die-cut label has.
        var path = Path()
        let count = corners.count
        for index in 0..<count {
            let corner = corners[index], next = corners[(index + 1) % count]
            if index == 0 {
                path.move(to: CGPoint(x: (corner.x + next.x) / 2, y: (corner.y + next.y) / 2))
            }
            let after = corners[(index + 2) % count]
            path.addArc(tangent1End: next, tangent2End: after, radius: 5)
        }
        path.closeSubpath()
        return path
    }()

    private func drawCase(_ context: inout GraphicsContext, _ size: CGSize) {
        let caseColor = Color(white: 0.115)
        let body = Path(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: 12)
        context.fill(body, with: .linearGradient(
            Gradient(colors: [Color(white: 0.135), caseColor, Color(white: 0.085)]),
            startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
        context.stroke(body, with: .color(Color(white: 0.27)), lineWidth: 1)

        // The lip along the front edge.
        context.stroke(
            lines([CGPoint(x: 10, y: 544), CGPoint(x: size.width - 10, y: 544)]), with: .color(Color(white: 0.05)), lineWidth: 1.5)

        // Battery door: it runs up to the top edge, with three grip ridges near the top.
        var door = Path()
        door.addLines([
            CGPoint(x: 89, y: 0), CGPoint(x: 89, y: 16), CGPoint(x: 94, y: 16), CGPoint(x: 94, y: 106),
            CGPoint(x: 206, y: 106), CGPoint(x: 206, y: 0),
        ])
        context.fill(door, with: .color(Color(white: 0.145)))
        context.stroke(door, with: .color(Color(white: 0.04)), lineWidth: 1.5)
        for index in 0..<3 {
            let y = 41 + CGFloat(index) * 7
            context.stroke(
                lines([CGPoint(x: 99, y: y), CGPoint(x: 201, y: y)]), with: .color(Color(white: 0.06)), lineWidth: 2.5)
            context.stroke(
                lines([CGPoint(x: 99, y: y + 2), CGPoint(x: 201, y: y + 2)]), with: .color(Color(white: 0.22)), lineWidth: 0.7)
        }

        // Along the top the case slopes away to a thinner edge. The slope catches the
        // light, and ends in a crease that runs the full width, door included, just
        // above the grips.
        let crease: CGFloat = 33
        var slope = context
        slope.clip(to: body)
        slope.fill(
            Path(CGRect(x: 0, y: 0, width: size.width, height: crease)),
            with: .linearGradient(
                Gradient(colors: [Color.white.opacity(0.075), Color.white.opacity(0.03)]),
                startPoint: .zero, endPoint: CGPoint(x: 0, y: crease)))
        context.stroke(
            lines([CGPoint(x: 1, y: crease), CGPoint(x: size.width - 1, y: crease)]), with: .color(Color(white: 0.05)), lineWidth: 1.5)
        context.stroke(
            lines([CGPoint(x: 1, y: crease + 1.5), CGPoint(x: size.width - 1, y: crease + 1.5)]),
            with: .color(Color(white: 0.2)), lineWidth: 0.7)

        // Rubber feet, one in each corner.
        for foot in [
            CGRect(x: 10, y: 58, width: 74, height: 48), CGRect(x: 718, y: 58, width: 74, height: 48),
            CGRect(x: 10, y: 452, width: 74, height: 48), CGRect(x: 718, y: 452, width: 74, height: 48),
        ] {
            let shape = Path(roundedRect: foot, cornerRadius: 4)
            context.fill(shape, with: .linearGradient(
                Gradient(colors: [Color(red: 0.20, green: 0.21, blue: 0.24), Color(red: 0.15, green: 0.16, blue: 0.18)]),
                startPoint: CGPoint(x: 0, y: foot.minY), endPoint: CGPoint(x: 0, y: foot.maxY)))
            context.stroke(shape, with: .color(Color(white: 0.05)), lineWidth: 1)
        }

        // The printed label: a matte black sticker, darker than the case it is stuck to.
        context.fill(Self.sticker, with: .color(Color(white: 0.045)))
        context.stroke(Self.sticker, with: .color(Color(white: 0.17)), lineWidth: 0.8)
    }

    // MARK: Drawing pieces

    /// One piece of a line of mixed lettering: its font and size, and how far it is
    /// dropped below the line, for subscripts, or raised above it.
    private struct Piece {
        var string: String
        var font = BackView.bold
        var size: CGFloat = 10
        var drop: CGFloat = 0

        static func plain(_ string: String, _ size: CGFloat = 10) -> Piece { Piece(string: string, size: size) }
        static func variable(_ string: String, _ size: CGFloat = 10) -> Piece {
            Piece(string: string, font: BackView.oblique, size: size)
        }
        static func low(_ string: String, _ size: CGFloat = 7) -> Piece { Piece(string: string, size: size, drop: 3) }
        static func high(_ string: String, _ size: CGFloat = 7) -> Piece { Piece(string: string, size: size, drop: -3.5) }
    }

    private func width(_ context: GraphicsContext, _ pieces: [Piece]) -> CGFloat {
        pieces.reduce(0) { total, piece in
            total + context.resolve(Text(piece.string).font(.custom(piece.font, size: piece.size)))
                .measure(in: CGSize(width: 1000, height: 100)).width
        }
    }

    /// Draws the pieces one after another along a line. `anchor` 0 starts them at the
    /// point, 0.5 centers them on it and 1 ends them there. Returns where they ended.
    @discardableResult
    private func run(
        _ context: inout GraphicsContext, _ pieces: [Piece], at point: CGPoint, anchor: CGFloat = 0
    ) -> CGFloat {
        var x = point.x - width(context, pieces) * anchor
        for piece in pieces {
            let resolved = context.resolve(
                Text(piece.string).font(.custom(piece.font, size: piece.size)).foregroundStyle(Self.ink))
            context.draw(resolved, at: CGPoint(x: x, y: point.y + piece.drop), anchor: .leading)
            x += resolved.measure(in: CGSize(width: 1000, height: 100)).width
        }
        return x
    }

    /// A letter with a bar over it, as the mean is written.
    private func barred(_ context: inout GraphicsContext, _ letter: String, at point: CGPoint, size: CGFloat = 10) {
        let piece = Piece.variable(letter, size)
        let half = width(context, [piece]) / 2
        run(&context, [piece], at: point, anchor: 0.5)
        stroke(&context, lines([CGPoint(x: point.x - half + 0.5, y: point.y - size * 0.42), CGPoint(x: point.x + half + 0.5, y: point.y - size * 0.42)]), width: 1)
    }

    /// One thing over another with a line between, centered on the point.
    private func fraction(_ context: inout GraphicsContext, _ top: [Piece], over bottom: [Piece], at point: CGPoint) {
        let half = max(width(context, top), width(context, bottom)) / 2 + 1
        run(&context, top, at: CGPoint(x: point.x, y: point.y - 5.6), anchor: 0.5)
        run(&context, bottom, at: CGPoint(x: point.x, y: point.y + 5.4), anchor: 0.5)
        stroke(&context, lines([CGPoint(x: point.x - half, y: point.y), CGPoint(x: point.x + half, y: point.y)]), width: 0.9)
    }

    /// A line with an arrowhead at its far end.
    private func arrow(_ context: inout GraphicsContext, from start: CGPoint, to end: CGPoint, head: CGFloat = 5, width: CGFloat = 1.2) {
        let angle = atan2(end.y - start.y, end.x - start.x)
        let base = CGPoint(x: end.x - cos(angle) * head, y: end.y - sin(angle) * head)
        stroke(&context, lines([start, base]), width: width)
        var tip = Path()
        tip.move(to: end)
        tip.addLine(to: CGPoint(x: base.x - sin(angle) * head * 0.5, y: base.y + cos(angle) * head * 0.5))
        tip.addLine(to: CGPoint(x: base.x + sin(angle) * head * 0.5, y: base.y - cos(angle) * head * 0.5))
        tip.closeSubpath()
        context.fill(tip, with: .color(Self.ink))
    }

    private func dashed(_ context: inout GraphicsContext, _ path: Path, width: CGFloat = 1.4) {
        context.stroke(path, with: .color(Self.ink), style: StrokeStyle(lineWidth: width, dash: [6, 3.5]))
    }

    /// A small key legend in its outlined box, centered on the point.
    private func key(_ context: inout GraphicsContext, _ pieces: [Piece], center: CGPoint, width: CGFloat, height: CGFloat = 11) {
        let rect = CGRect(x: center.x - width / 2, y: center.y - height / 2, width: width, height: height)
        stroke(&context, Path(rect), width: 1.1)
        run(&context, pieces, at: CGPoint(x: center.x, y: center.y + 0.3), anchor: 0.5)
    }

    // MARK: Battery

    private func drawBatteryDiagram(_ context: inout GraphicsContext) {
        // The mark beside the cells, with its number.
        let mark = CGRect(x: 38, y: 149, width: 25, height: 25)
        stroke(&context, Path(ellipseIn: mark), width: 1.3)
        stroke(&context, Path(ellipseIn: mark.insetBy(dx: 4, dy: 4)), width: 1)
        var hook = Path()
        hook.addArc(center: CGPoint(x: mark.midX, y: mark.midY), radius: 4.5, startAngle: .degrees(200), endAngle: .degrees(20), clockwise: false)
        stroke(&context, hook, width: 1)
        text(&context, "871B", at: CGPoint(x: mark.maxX - 1, y: mark.maxY - 3), size: 7.5, anchor: .leading)

        // Three cells side by side, each with a rounded end and its terminal cap.
        for index in 0..<3 {
            let x = 108 + CGFloat(index) * 40
            let top: CGFloat = 131, bottom: CGFloat = 200
            var cell = Path()
            cell.move(to: CGPoint(x: x, y: top))
            cell.addLine(to: CGPoint(x: x + 17, y: top))
            cell.addQuadCurve(to: CGPoint(x: x + 27, y: top + 11), control: CGPoint(x: x + 27, y: top))
            cell.addLine(to: CGPoint(x: x + 27, y: bottom - 11))
            cell.addQuadCurve(to: CGPoint(x: x + 17, y: bottom), control: CGPoint(x: x + 27, y: bottom))
            cell.addLine(to: CGPoint(x: x, y: bottom))
            cell.closeSubpath()
            stroke(&context, cell, width: 1.9)
            var cap = Path()
            cap.move(to: CGPoint(x: x + 27, y: top + 11))
            cap.addQuadCurve(to: CGPoint(x: x + 33, y: top + 17), control: CGPoint(x: x + 33, y: top + 11))
            cap.addLine(to: CGPoint(x: x + 33, y: bottom - 17))
            cap.addQuadCurve(to: CGPoint(x: x + 27, y: bottom - 11), control: CGPoint(x: x + 33, y: bottom - 11))
            stroke(&context, cap, width: 1.5)
        }
        text(&context, "#1", at: CGPoint(x: 200, y: 167), size: 10)
    }

    // MARK: Conversions

    private func drawConversions(_ context: inout GraphicsContext) {
        let box = CGRect(x: 288, y: 99, width: 163, height: 97)
        stroke(&context, Path(box), width: 2.1)
        let rows = [("cm ÷ 2.54", "in"), ("kg × 2.204622622", "lbm"), ("ℓ ÷ 3.785411784", "gal"), ("°C × 1.8 + 32", "°F")]
        let height = box.height / CGFloat(rows.count)
        for (index, row) in rows.enumerated() {
            let y = box.minY + height * (CGFloat(index) + 0.5)
            if index > 0 {
                stroke(&context, lines([CGPoint(x: box.minX, y: y - height / 2), CGPoint(x: box.maxX, y: y - height / 2)]), width: 1.2)
            }
            let end = run(&context, [.plain(row.0, 12)], at: CGPoint(x: box.minX + 6, y: y + 0.3))
            arrow(&context, from: CGPoint(x: max(end + 2, box.maxX - 48), y: y), to: CGPoint(x: box.maxX - 31, y: y), head: 6, width: 1.6)
            run(&context, [.plain(row.1, 12)], at: CGPoint(x: box.maxX - 28, y: y + 0.3))
        }
    }

    // MARK: ISG and DSE

    /// The loop counter in the Index register: what ISG and DSE add or take away, what
    /// they compare with, and which way each goes on to the next line or past it.
    private func drawCounterBox(_ context: inout GraphicsContext) {
        let box = CGRect(x: 460, y: 99, width: 246, height: 186)
        stroke(&context, Path(box), width: 2.1)
        run(&context, [.plain("R", 11.5), .low("I", 8), .plain(" = nnnnn.xxxyy", 11.5)], at: CGPoint(x: box.midX, y: box.minY + 21), anchor: 0.5)

        // The three outcomes, each in its own box.
        let outcomes: [(String, String, CGFloat, CGFloat)] = [
            ("nnnnn + yy", "≤ xxx", 470, 69), ("nnnnn ± yy", "> xxx", 547, 72), ("nnnnn − yy", "≤ xxx", 628, 69),
        ]
        let outcomeTop = box.minY + 39.5, outcomeBottom = outcomeTop + 29
        for outcome in outcomes {
            let rect = CGRect(x: outcome.2, y: outcomeTop, width: outcome.3, height: outcomeBottom - outcomeTop)
            stroke(&context, Path(rect), width: 1.2)
            run(&context, [.plain(outcome.0, 11.5)], at: CGPoint(x: rect.midX, y: rect.minY + 8.5), anchor: 0.5)
            run(&context, [.plain(outcome.1, 11.5)], at: CGPoint(x: rect.midX, y: rect.minY + 20.8), anchor: 0.5)
        }

        // Each instruction as a line of a program among its neighbors, with the path
        // that goes on to the next line at its left and the one that skips it at its right.
        let top = outcomeBottom, bottom = box.maxY - 20, cell: CGFloat = 21.8
        for (name, center) in [("ISG", CGFloat(521.5)), ("DSE", CGFloat(647))] {
            let stack = CGRect(x: center - 22, y: bottom - cell * 4, width: 44, height: cell * 4)
            stroke(&context, Path(stack), width: 1.2)
            for index in 1..<4 {
                let y = stack.minY + cell * CGFloat(index)
                stroke(&context, lines([CGPoint(x: stack.minX, y: y), CGPoint(x: stack.maxX, y: y)]), width: 1.2)
            }
            key(&context, [.plain(name, 10.5)], center: CGPoint(x: stack.midX, y: stack.minY + cell * 1.5), width: 31, height: 15)

            arrow(&context, from: CGPoint(x: center - 38.5, y: top), to: CGPoint(x: center - 38.5, y: bottom), head: 7, width: 1.4)
            let skip = center + 38.5, from = stack.minY + cell * 2 - 4, to = stack.minY + cell * 3
            stroke(&context, lines([CGPoint(x: skip, y: top), CGPoint(x: skip, y: from)]), width: 1.4)
            var around = Path()
            around.addArc(center: CGPoint(x: skip, y: (from + to) / 2), radius: (to - from) / 2, startAngle: .degrees(-90), endAngle: .degrees(90), clockwise: false)
            context.stroke(around, with: .color(Self.ink), style: StrokeStyle(lineWidth: 1.5, dash: [6, 3.5]))
            arrow(&context, from: CGPoint(x: skip, y: to), to: CGPoint(x: skip, y: bottom), head: 7, width: 1.4)
        }
    }

    // MARK: Errors

    private func drawErrorTable(_ context: inout GraphicsContext) {
        let left: CGFloat = 459.5, right: CGFloat = 706, top: CGFloat = 299.5
        let number: CGFloat = 506, header: CGFloat = 21, row: CGFloat = 21.7
        let size: CGFloat = 11.5
        let errors: [[Piece]] = [
            [.plain("y ÷ 0,  LN 0, ...", size)],
            [.plain("(R", size), .low("n", 8), .plain(") > 9.999999999 × 10", size), .high("99", 8)],
            [.plain("Σ Error", size)],
            [.plain("R > MEM", size)],
            [.plain("LBL?, GTO > MEM, PRGM > 203", size)],
            [.plain("> 4 ", size)],
            [.plain("SF > 1, CF > 1, F? > 1", size)],
        ]
        let rows = top + header, bottom = rows + row * CGFloat(errors.count)

        stroke(&context, Path(CGRect(x: left, y: top, width: right - left, height: bottom - top)), width: 2.1)
        stroke(&context, lines([CGPoint(x: number, y: top), CGPoint(x: number, y: bottom)]), width: 1.2)
        run(&context, [.plain("Error", 11)], at: CGPoint(x: (left + number) / 2, y: top + header / 2 + 0.3), anchor: 0.5)
        for (index, error) in errors.enumerated() {
            let lineY = rows + row * CGFloat(index)
            stroke(&context, lines([CGPoint(x: left, y: lineY), CGPoint(x: right, y: lineY)]), width: 1.2)
            let y = lineY + row / 2 + 0.3
            run(&context, [.plain(String(index), size)], at: CGPoint(x: (left + number) / 2, y: y), anchor: 0.5)
            let end = run(&context, error, at: CGPoint(x: number + 8, y: y))
            if index == 5 {
                key(&context, [.plain("RTN", 9.5)], center: CGPoint(x: end + 14.5, y: y - 0.3), width: 28, height: 13.5)
            }
        }
    }

    // MARK: Statistics registers

    private func drawSumsTable(_ context: inout GraphicsContext) {
        let box = CGRect(x: 30, y: 209.5, width: 68, height: 159.5), header: CGFloat = 20
        stroke(&context, Path(box), width: 2.1)
        stroke(&context, lines([CGPoint(x: box.minX, y: box.minY + header), CGPoint(x: box.maxX, y: box.minY + header)]), width: 1.2)
        run(&context, [.plain("Σ", 12)], at: CGPoint(x: box.midX, y: box.minY + header / 2 + 0.3), anchor: 0.5)
        let size: CGFloat = 11
        let sums: [[Piece]] = [
            [.variable("n", size)], [.plain("Σ", size), .variable("x", size)], [.plain("Σ", size), .variable("x", size), .high("2")],
            [.plain("Σ", size), .variable("y", size)], [.plain("Σ", size), .variable("y", size), .high("2")],
            [.plain("Σ", size), .variable("xy", size)],
        ]
        for (index, sum) in sums.enumerated() {
            let y = box.minY + 34 + 22.6 * CGFloat(index)
            // The names start at the left, all but n, which sits beside its arrow.
            let end = index == 0
                ? run(&context, sum, at: CGPoint(x: box.minX + 24, y: y), anchor: 1)
                : run(&context, sum, at: CGPoint(x: box.minX + 4.5, y: y))
            arrow(&context, from: CGPoint(x: max(end + 2.5, box.minX + 29), y: y), to: CGPoint(x: box.minX + 46, y: y), head: 6, width: 1.6)
            run(&context, [.plain("R", size), .low(String(index), 7.5)], at: CGPoint(x: box.minX + 49, y: y))
        }
    }

    // MARK: What the two-number functions take and give

    private func drawFunctionTable(_ context: inout GraphicsContext) {
        // The frame around the table and the two pictures beside it.
        let frame = CGRect(x: 108, y: 209.5, width: 343, height: 262.5)
        stroke(&context, Path(frame), width: 2.1)

        let left: CGFloat = 118, top: CGFloat = 228, header: CGFloat = 23.3, row: CGFloat = 22
        let keys: CGFloat = 168.5, xs: CGFloat = 232.5, right: CGFloat = 273.5
        let bottom = top + header + row * 9
        stroke(&context, Path(CGRect(x: left, y: top, width: right - left, height: bottom - top)), width: 1.5)
        for x in [keys, xs] {
            stroke(&context, lines([CGPoint(x: x, y: top), CGPoint(x: x, y: bottom)]), width: 1.2)
        }
        run(&context, [.plain("X", 12.5)], at: CGPoint(x: (keys + xs) / 2, y: top + header / 2 + 0.3), anchor: 0.5)
        run(&context, [.plain("Y", 12.5)], at: CGPoint(x: (xs + right) / 2, y: top + header / 2 + 0.3), anchor: 0.5)

        let size: CGFloat = 11.5, legend: CGFloat = 9.5, tall: CGFloat = 14
        let xMiddle = (keys + xs) / 2, yMiddle = (xs + right) / 2, keyMiddle = (left + keys) / 2
        for index in 0..<9 {
            let lineY = top + header + row * CGFloat(index)
            stroke(&context, lines([CGPoint(x: left, y: lineY), CGPoint(x: right, y: lineY)]), width: 1.2)
            let y = lineY + row / 2 + 0.3
            let xAt = CGPoint(x: xMiddle, y: y), yAt = CGPoint(x: yMiddle, y: y), keyAt = CGPoint(x: keyMiddle, y: y)
            switch index {
            case 0:
                key(&context, [.plain("→P", legend)], center: keyAt, width: 28, height: tall)
                run(&context, [.variable("r", size)], at: xAt, anchor: 0.5)
                run(&context, [.variable("θ", size)], at: yAt, anchor: 0.5)
            case 1:
                key(&context, [.plain("→R", legend)], center: keyAt, width: 28, height: tall)
                run(&context, [.variable("x", size)], at: xAt, anchor: 0.5)
                run(&context, [.variable("y", size)], at: yAt, anchor: 0.5)
            case 2:
                key(&context, [], center: keyAt, width: 18, height: tall)
                barred(&context, "x", at: CGPoint(x: keyAt.x, y: keyAt.y + 0.8), size: legend)
                barred(&context, "x", at: xAt, size: size)
                barred(&context, "y", at: yAt, size: size)
            case 3:
                key(&context, [.variable("s", legend)], center: keyAt, width: 18, height: tall)
                run(&context, [.variable("s", size), .low("x", 8)], at: xAt, anchor: 0.5)
                run(&context, [.variable("s", size), .low("y", 8)], at: yAt, anchor: 0.5)
            case 4:
                key(&context, [.variable("ŷ", legend), .plain(", ", legend), .variable("r", legend)], center: keyAt, width: 28, height: tall)
                run(&context, [.variable("ŷ", size)], at: xAt, anchor: 0.5)
                run(&context, [.variable("r", size)], at: yAt, anchor: 0.5)
            case 5:
                key(&context, [.plain("L.R.", legend)], center: keyAt, width: 30, height: tall)
                run(&context, [.variable("B", size)], at: xAt, anchor: 0.5)
                run(&context, [.variable("A", size)], at: yAt, anchor: 0.5)
            case 6:
                key(&context, [.plain("RCL", 8.5)], center: CGPoint(x: keyAt.x - 11.5, y: y), width: 22, height: tall)
                key(&context, [.plain("Σ+", legend)], center: CGPoint(x: keyAt.x + 12.5, y: y), width: 21, height: tall)
                run(&context, [.plain("Σ", size), .variable("x", size)], at: xAt, anchor: 0.5)
                run(&context, [.plain("Σ", size), .variable("y", size)], at: yAt, anchor: 0.5)
            case 7:
                key(&context, [.plain("%", legend)], center: keyAt, width: 20, height: tall)
                fraction(&context, [.variable("x·y", 8.5)], over: [.plain("100", 8)], at: xAt)
                run(&context, [.variable("y", size)], at: yAt, anchor: 0.5)
            default:
                key(&context, [.plain("Δ%", legend)], center: keyAt, width: 26, height: tall)
                fraction(&context, [.variable("x−y", 8.5)], over: [.variable("y", 8.5)], at: CGPoint(x: xMiddle - 15, y: y - 0.5))
                run(&context, [.plain("× 100", 8.5)], at: CGPoint(x: xMiddle - 2, y: y))
                run(&context, [.variable("y", size)], at: yAt, anchor: 0.5)
            }
        }

        // A brace gathers rows and points at the picture of what they work out.
        func brace(rows first: Int, count: Int, past: CGFloat) {
            let from = top + header + row * CGFloat(first) - past, to = from + row * CGFloat(count) + past * 2, middle = (from + to) / 2
            let x = right + 5, curl = min(6, (to - from) / 4)
            var path = Path()
            path.move(to: CGPoint(x: x, y: from))
            path.addQuadCurve(to: CGPoint(x: x + 4, y: from + curl), control: CGPoint(x: x + 4, y: from))
            path.addLine(to: CGPoint(x: x + 4, y: middle - curl))
            path.addQuadCurve(to: CGPoint(x: x + 8, y: middle), control: CGPoint(x: x + 4, y: middle))
            path.addQuadCurve(to: CGPoint(x: x + 4, y: middle + curl), control: CGPoint(x: x + 4, y: middle))
            path.addLine(to: CGPoint(x: x + 4, y: to - curl))
            path.addQuadCurve(to: CGPoint(x: x, y: to), control: CGPoint(x: x + 4, y: to))
            stroke(&context, path, width: 1.4)
            arrow(&context, from: CGPoint(x: x + 13, y: middle), to: CGPoint(x: x + 28, y: middle), head: 6, width: 1.6)
        }

        // Rectangular and polar: r and θ, or x and y, name the same point.
        brace(rows: 0, count: 2, past: 3)
        let plotLeft: CGFloat = 313.5, plotRight: CGFloat = 440
        let polarTop: CGFloat = 245.5, polarBottom: CGFloat = 310.5
        stroke(&context, lines([CGPoint(x: plotLeft, y: polarTop - 9.5), CGPoint(x: plotLeft, y: polarBottom), CGPoint(x: plotRight, y: polarBottom)]), width: 1.3)
        dashed(&context, lines([CGPoint(x: plotLeft, y: polarTop), CGPoint(x: plotRight, y: polarTop), CGPoint(x: plotRight, y: polarBottom)]))
        arrow(&context, from: CGPoint(x: plotLeft, y: polarBottom), to: CGPoint(x: plotRight - 1, y: polarTop + 0.5), head: 7, width: 1.3)
        run(&context, [.variable("x", 10.5)], at: CGPoint(x: (plotLeft + plotRight) / 2, y: polarTop - 9), anchor: 0.5)
        run(&context, [.variable("y", 10.5)], at: CGPoint(x: plotRight - 9, y: (polarTop + polarBottom) / 2 + 1), anchor: 0.5)
        run(&context, [.variable("r", 10.5)], at: CGPoint(x: plotLeft + 56, y: polarBottom - 38), anchor: 0.5)
        let slope = atan2(polarBottom - polarTop, plotRight - plotLeft), radius: CGFloat = 104
        var angle = Path()
        angle.addArc(center: CGPoint(x: plotLeft, y: polarBottom), radius: radius, startAngle: .radians(-0.03), endAngle: .radians(-slope + 0.09), clockwise: true)
        stroke(&context, angle, width: 1.2)
        let tip = CGPoint(x: plotLeft + radius * cos(slope - 0.04), y: polarBottom - radius * sin(slope - 0.04))
        arrow(&context, from: CGPoint(x: tip.x + 2.8, y: tip.y + 6), to: tip, head: 6, width: 1)
        run(&context, [.variable("θ", 10.5)], at: CGPoint(x: plotLeft + 91, y: polarBottom - 19), anchor: 0.5)

        // Linear regression: the line through the points, its slope A and intercept B.
        brace(rows: 5, count: 1, past: 1)
        let fitTop: CGFloat = 348, fitBottom: CGFloat = 445
        stroke(&context, lines([CGPoint(x: plotLeft, y: fitTop), CGPoint(x: plotLeft, y: fitBottom)]), width: 1.3)
        stroke(&context, lines([CGPoint(x: plotLeft - 6, y: fitBottom), CGPoint(x: plotRight, y: fitBottom)]), width: 1.3)
        let start = CGPoint(x: plotLeft - 5.5, y: 439.2), end = CGPoint(x: 433.5, y: 366.6)
        stroke(&context, lines([start, end]), width: 1.3)
        func on(_ x: CGFloat) -> CGPoint {
            CGPoint(x: x, y: start.y + (end.y - start.y) * (x - start.x) / (end.x - start.x))
        }
        let intercept = on(plotLeft), near = on(343), far = on(420)
        for point in [intercept, near, far] {
            context.fill(Path(ellipseIn: CGRect(x: point.x - 2.8, y: point.y - 2.8, width: 5.6, height: 5.6)), with: .color(Self.ink))
        }
        dashed(&context, lines([near, CGPoint(x: far.x, y: near.y), far]))
        run(&context, [.variable("A = y/x", 11)], at: CGPoint(x: 361, y: 375.5), anchor: 0.5)
        run(&context, [.variable("x", 10.5)], at: CGPoint(x: (near.x + far.x) / 2, y: near.y + 9.5), anchor: 0.5)
        run(&context, [.variable("y", 10.5)], at: CGPoint(x: far.x + 9, y: (near.y + far.y) / 2 + 2), anchor: 0.5)
        run(&context, [.variable("B", 10)], at: CGPoint(x: plotLeft + 14, y: fitBottom - 7.5), anchor: 0.5)
    }

    // MARK: Credit

    /// Where the real label has its notice of compliance: three lines set sideways
    /// between the feet at the right, read from the bottom up. This has two.
    private func drawCredit(_ context: inout GraphicsContext) {
        var turned = context
        turned.translateBy(x: 721, y: 343)
        turned.rotate(by: .degrees(-90))
        let linesOfText = ["\u{201C}Built with admiration and care", "by softwarenerd using AI.\u{201D}"]
        for (index, string) in linesOfText.enumerated() {
            turned.draw(
                Text(string).font(.custom("Helvetica-Bold", size: 9.5)).kerning(0.6).foregroundStyle(Self.ink),
                at: CGPoint(x: index == 0 ? 0 : 5, y: CGFloat(index) * 13), anchor: .topLeading)
        }
    }
}
