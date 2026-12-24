import SwiftUI

// MARK: - FinanceWeb Minimal Line Icons (24x24 grid)

/// Exact SwiftUI `Shape` port of all 54 minimalist line icons from `js/icons.js` on a 24×24 coordinate grid.
public struct FinanceIconShape: Shape {
    public let name: String

    public init(name: String) {
        self.name = name
    }

    public func path(in rect: CGRect) -> Path {
        let sx = rect.width / 24.0
        let sy = rect.height / 24.0
        let s = min(sx, sy)
        let ox = rect.minX + (rect.width - 24.0 * s) / 2.0
        let oy = rect.minY + (rect.height - 24.0 * s) / 2.0

        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: ox + x * s, y: oy + y * s)
        }
        func rc(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect {
            CGRect(x: ox + x * s, y: oy + y * s, width: w * s, height: h * s)
        }

        var p = Path()

        switch name {
        case "home":
            p.move(to: pt(3, 10.6)); p.addLine(to: pt(12, 3.5)); p.addLine(to: pt(21, 10.6))
            p.move(to: pt(5.5, 9.7)); p.addLine(to: pt(5.5, 20)); p.addLine(to: pt(18.5, 20)); p.addLine(to: pt(18.5, 9.7))

        case "receipt":
            p.move(to: pt(6, 3.5)); p.addLine(to: pt(18, 3.5)); p.addLine(to: pt(18, 20.5))
            p.addLine(to: pt(15, 18.7)); p.addLine(to: pt(12, 20.5)); p.addLine(to: pt(9, 18.7)); p.addLine(to: pt(6, 20.5)); p.closeSubpath()
            p.move(to: pt(9.2, 8.4)); p.addLine(to: pt(14.8, 8.4))
            p.move(to: pt(9.2, 12)); p.addLine(to: pt(14.8, 12))

        case "plus":
            p.move(to: pt(12, 5.5)); p.addLine(to: pt(12, 18.5))
            p.move(to: pt(5.5, 12)); p.addLine(to: pt(18.5, 12))

        case "minus":
            p.move(to: pt(5.5, 12)); p.addLine(to: pt(18.5, 12))

        case "bank":
            p.move(to: pt(3.4, 9.6)); p.addLine(to: pt(12, 4.6)); p.addLine(to: pt(20.6, 9.6))
            p.move(to: pt(5.6, 10.4)); p.addLine(to: pt(5.6, 17.6))
            p.move(to: pt(12, 10.4)); p.addLine(to: pt(12, 17.6))
            p.move(to: pt(18.4, 10.4)); p.addLine(to: pt(18.4, 17.6))
            p.move(to: pt(3.4, 19.4)); p.addLine(to: pt(20.6, 19.4))

        case "more":
            p.addEllipse(in: rc(4.2, 10.7, 2.6, 2.6))
            p.addEllipse(in: rc(10.7, 10.7, 2.6, 2.6))
            p.addEllipse(in: rc(17.2, 10.7, 2.6, 2.6))

        case "bell":
            p.move(to: pt(7, 10.4))
            p.addArc(center: pt(12, 10.4), radius: 5 * s, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
            p.addLine(to: pt(17, 16.2)); p.addLine(to: pt(18.6, 18)); p.addLine(to: pt(5.4, 18)); p.addLine(to: pt(7, 16.2)); p.closeSubpath()
            p.move(to: pt(10.4, 20.2)); p.addLine(to: pt(13.6, 20.2))

        case "arrow_out":
            p.move(to: pt(17, 7)); p.addLine(to: pt(7, 17))
            p.move(to: pt(8, 7)); p.addLine(to: pt(17, 7)); p.addLine(to: pt(17, 16))

        case "search":
            p.addEllipse(in: rc(4.8, 4.8, 12.4, 12.4))
            p.move(to: pt(15.6, 15.6)); p.addLine(to: pt(19.6, 19.6))

        case "filter":
            p.move(to: pt(4.5, 7)); p.addLine(to: pt(19.5, 7))
            p.move(to: pt(7.5, 12)); p.addLine(to: pt(16.5, 12))
            p.move(to: pt(10.5, 17)); p.addLine(to: pt(13.5, 17))

        case "chev_right":
            p.move(to: pt(9, 6)); p.addLine(to: pt(15, 12)); p.addLine(to: pt(9, 18))

        case "chev_left":
            p.move(to: pt(15, 6)); p.addLine(to: pt(9, 12)); p.addLine(to: pt(15, 18))

        case "close":
            p.move(to: pt(6, 6)); p.addLine(to: pt(18, 18))
            p.move(to: pt(18, 6)); p.addLine(to: pt(6, 18))

        case "up":
            p.move(to: pt(12, 19)); p.addLine(to: pt(12, 5.6))
            p.move(to: pt(6.6, 11)); p.addLine(to: pt(12, 5.6)); p.addLine(to: pt(17.4, 11))

        case "down":
            p.move(to: pt(12, 5.6)); p.addLine(to: pt(12, 19))
            p.move(to: pt(6.6, 13.6)); p.addLine(to: pt(12, 19)); p.addLine(to: pt(17.4, 13.6))

        case "cart":
            p.move(to: pt(5, 9)); p.addLine(to: pt(19, 9)); p.addLine(to: pt(17.7, 19.5)); p.addLine(to: pt(6.3, 19.5)); p.closeSubpath()
            p.move(to: pt(9, 9)); p.addLine(to: pt(9, 7))
            p.addArc(center: pt(12, 7), radius: 3 * s, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
            p.addLine(to: pt(15, 9))

        case "bowl":
            p.move(to: pt(4, 11)); p.addLine(to: pt(20, 11))
            p.move(to: pt(6, 11)); p.addLine(to: pt(6, 12))
            p.addArc(center: pt(12, 12), radius: 6 * s, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: true)
            p.addLine(to: pt(18, 11))
            p.move(to: pt(9, 7.5)); p.addCurve(to: pt(10.5, 5), control1: pt(9, 6.5), control2: pt(9.6, 5.5))
            p.move(to: pt(13, 7.5)); p.addCurve(to: pt(14.5, 5), control1: pt(13, 6.5), control2: pt(13.6, 5.5))

        case "car":
            p.move(to: pt(5, 16)); p.addLine(to: pt(5, 9.5)); p.addLine(to: pt(7, 5)); p.addLine(to: pt(17, 5)); p.addLine(to: pt(19, 9.5)); p.addLine(to: pt(19, 16))
            p.addRect(rc(3.5, 16, 17, 3))
            p.move(to: pt(5, 9.5)); p.addLine(to: pt(19, 9.5))

        case "house":
            p.move(to: pt(4, 11)); p.addLine(to: pt(12, 4.5)); p.addLine(to: pt(20, 11))
            p.move(to: pt(6, 9.5)); p.addLine(to: pt(6, 19.5)); p.addLine(to: pt(18, 19.5)); p.addLine(to: pt(18, 9.5))
            p.move(to: pt(10, 19.5)); p.addLine(to: pt(10, 14.5)); p.addLine(to: pt(14, 14.5)); p.addLine(to: pt(14, 19.5))

        case "bolt":
            p.move(to: pt(13, 3.5)); p.addLine(to: pt(6, 13.5)); p.addLine(to: pt(11.5, 13.5))
            p.addLine(to: pt(10.5, 20.5)); p.addLine(to: pt(18, 10)); p.addLine(to: pt(12.5, 10)); p.closeSubpath()

        case "health":
            p.move(to: pt(12, 20))
            p.addCurve(to: pt(4.5, 10), control1: pt(8, 16.5), control2: pt(4.5, 13.8))
            p.addCurve(to: pt(8.5, 5.8), control1: pt(4.5, 7.4), control2: pt(6.2, 5.8))
            p.addCurve(to: pt(12, 7.6), control1: pt(10.1, 5.8), control2: pt(11.3, 6.5))
            p.addCurve(to: pt(15.5, 5.8), control1: pt(12.7, 6.5), control2: pt(13.9, 5.8))
            p.addCurve(to: pt(19.5, 10), control1: pt(17.8, 5.8), control2: pt(19.5, 7.4))
            p.addCurve(to: pt(12, 20), control1: pt(19.5, 13.8), control2: pt(16, 16.5))
            p.closeSubpath()

        case "shirt":
            p.move(to: pt(8.5, 4.5)); p.addLine(to: pt(4, 7.5)); p.addLine(to: pt(6, 11)); p.addLine(to: pt(8, 10))
            p.addLine(to: pt(8, 19.5)); p.addLine(to: pt(16, 19.5)); p.addLine(to: pt(16, 10)); p.addLine(to: pt(18, 11))
            p.addLine(to: pt(20, 7.5)); p.addLine(to: pt(15.5, 4.5))
            p.addQuadCurve(to: pt(8.5, 4.5), control: pt(12, 7.8))

        case "book":
            p.move(to: pt(5, 19.5)); p.addLine(to: pt(5, 5.5))
            p.addQuadCurve(to: pt(7, 3.5), control: pt(5, 3.5))
            p.addLine(to: pt(19, 3.5)); p.addLine(to: pt(19, 17.5)); p.addLine(to: pt(7, 17.5))
            p.addQuadCurve(to: pt(5, 19.5), control: pt(5, 17.5))
            p.addQuadCurve(to: pt(7, 21.5), control: pt(5, 21.5))
            p.addLine(to: pt(19, 21.5)); p.addLine(to: pt(19, 17.5))

        case "fun":
            p.addEllipse(in: rc(4, 4, 16, 16))
            p.move(to: pt(8.8, 14.2)); p.addQuadCurve(to: pt(15.2, 14.2), control: pt(12, 17.4))
            p.move(to: pt(9.5, 9.5)); p.addLine(to: pt(9.5, 10.5))
            p.move(to: pt(14.5, 9.5)); p.addLine(to: pt(14.5, 10.5))

        case "family":
            p.move(to: pt(5, 19.5)); p.addLine(to: pt(5, 18))
            p.addArc(center: pt(9, 18), radius: 4 * s, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
            p.addLine(to: pt(13, 19.5))
            p.addEllipse(in: rc(6, 5.5, 6, 6))
            p.addArc(center: pt(15, 9), radius: 2.5 * s, startAngle: .degrees(90), endAngle: .degrees(270), clockwise: true)
            p.move(to: pt(16, 14.5))
            p.addArc(center: pt(16, 18), radius: 3.5 * s, startAngle: .degrees(270), endAngle: .degrees(0), clockwise: false)
            p.addLine(to: pt(19.5, 19.5))

        case "phone":
            p.addRoundedRect(in: rc(7.5, 3.5, 9, 17), cornerSize: CGSize(width: 1.5 * s, height: 1.5 * s))
            p.move(to: pt(11, 17.5)); p.addLine(to: pt(13, 17.5))

        case "wrench":
            p.move(to: pt(14.5, 5))
            p.addCurve(to: pt(9.6, 10.2), control1: pt(11.3, 4.8), control2: pt(9.2, 7.6))
            p.addLine(to: pt(4, 15.8)); p.addLine(to: pt(6.2, 18)); p.addLine(to: pt(11.8, 12.4))
            p.addCurve(to: pt(17, 7.5), control1: pt(14.5, 12.8), control2: pt(17.2, 10.5))
            p.addLine(to: pt(14.5, 10)); p.addLine(to: pt(12.5, 8)); p.closeSubpath()

        case "wallet":
            p.addRect(rc(3.5, 6.5, 17, 11))
            p.addEllipse(in: rc(9.6, 9.6, 4.8, 4.8))

        case "briefcase":
            p.addRect(rc(4, 8.5, 16, 10.5))
            p.move(to: pt(8.5, 8.5)); p.addLine(to: pt(8.5, 6)); p.addLine(to: pt(15.5, 6)); p.addLine(to: pt(15.5, 8.5))
            p.move(to: pt(4, 13)); p.addLine(to: pt(20, 13))

        case "gift":
            p.addRect(rc(4.5, 10, 15, 3))
            p.move(to: pt(6, 13)); p.addLine(to: pt(6, 19.5)); p.addLine(to: pt(18, 19.5)); p.addLine(to: pt(18, 13))
            p.move(to: pt(12, 10)); p.addLine(to: pt(12, 19.5))
            p.move(to: pt(12, 10)); p.addCurve(to: pt(7, 8.5), control1: pt(10.5, 7), control2: pt(7, 6.5))
            p.addCurve(to: pt(12, 10), control1: pt(7, 10), control2: pt(10, 10))
            p.move(to: pt(12, 10)); p.addCurve(to: pt(17, 8.5), control1: pt(13.5, 7), control2: pt(17, 6.5))
            p.addCurve(to: pt(12, 10), control1: pt(17, 10), control2: pt(14, 10))

        case "coins":
            p.addEllipse(in: rc(5, 5.5, 14, 5))
            p.move(to: pt(5, 8)); p.addLine(to: pt(5, 12))
            p.addCurve(to: pt(12, 14.5), control1: pt(5, 13.4), control2: pt(8.1, 14.5))
            p.addCurve(to: pt(19, 12), control1: pt(15.9, 14.5), control2: pt(19, 13.4))
            p.addLine(to: pt(19, 8))
            p.move(to: pt(5, 12)); p.addLine(to: pt(5, 16))
            p.addCurve(to: pt(12, 18.5), control1: pt(5, 17.4), control2: pt(8.1, 18.5))
            p.addCurve(to: pt(19, 16), control1: pt(15.9, 18.5), control2: pt(19, 17.4))
            p.addLine(to: pt(19, 12))

        case "safe":
            p.addRect(rc(5, 5.5, 14, 13))
            p.addEllipse(in: rc(9, 9, 6, 6))
            p.move(to: pt(7, 18.5)); p.addLine(to: pt(7, 20))
            p.move(to: pt(17, 18.5)); p.addLine(to: pt(17, 20))

        case "chart":
            p.move(to: pt(5, 19)); p.addLine(to: pt(5, 11))
            p.move(to: pt(10, 19)); p.addLine(to: pt(10, 6))
            p.move(to: pt(15, 19)); p.addLine(to: pt(15, 14))
            p.move(to: pt(20, 19)); p.addLine(to: pt(20, 9))

        case "list":
            p.move(to: pt(4, 7)); p.addLine(to: pt(20, 7))
            p.move(to: pt(4, 12)); p.addLine(to: pt(20, 12))
            p.move(to: pt(4, 17)); p.addLine(to: pt(14, 17))

        case "moon":
            p.move(to: pt(19, 14.5))
            p.addArc(center: pt(12.2, 12.2), radius: 7.5 * s, startAngle: .degrees(18), endAngle: .degrees(248), clockwise: false)
            p.addCurve(to: pt(19, 14.5), control1: pt(7.8, 11.2), control2: pt(13.2, 16.4))
            p.closeSubpath()

        case "globe":
            p.addEllipse(in: rc(4, 4, 16, 16))
            p.move(to: pt(4, 12)); p.addLine(to: pt(20, 12))
            p.move(to: pt(12, 4)); p.addCurve(to: pt(12, 20), control1: pt(14.5, 6.6), control2: pt(14.5, 17.4))
            p.move(to: pt(12, 4)); p.addCurve(to: pt(12, 20), control1: pt(9.5, 6.6), control2: pt(9.5, 17.4))

        case "lock":
            p.addRect(rc(6, 10.5, 12, 9))
            p.move(to: pt(9, 10.5)); p.addLine(to: pt(9, 8))
            p.addArc(center: pt(12, 8), radius: 3 * s, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
            p.addLine(to: pt(15, 10.5))

        case "download":
            p.move(to: pt(12, 4)); p.addLine(to: pt(12, 15))
            p.move(to: pt(7.5, 10.5)); p.addLine(to: pt(12, 15)); p.addLine(to: pt(16.5, 10.5))
            p.move(to: pt(5, 19.5)); p.addLine(to: pt(19, 19.5))

        case "upload":
            p.move(to: pt(12, 15)); p.addLine(to: pt(12, 4))
            p.move(to: pt(7.5, 8.5)); p.addLine(to: pt(12, 4)); p.addLine(to: pt(16.5, 8.5))
            p.move(to: pt(5, 19.5)); p.addLine(to: pt(19, 19.5))

        case "share":
            p.move(to: pt(12, 14)); p.addLine(to: pt(12, 4))
            p.move(to: pt(8, 7.5)); p.addLine(to: pt(12, 3.5)); p.addLine(to: pt(16, 7.5))
            p.move(to: pt(6, 11)); p.addLine(to: pt(6, 19.5)); p.addLine(to: pt(18, 19.5)); p.addLine(to: pt(18, 11))

        case "trash":
            p.move(to: pt(5, 7)); p.addLine(to: pt(19, 7))
            p.move(to: pt(9.5, 7)); p.addLine(to: pt(9.5, 5)); p.addLine(to: pt(14.5, 5)); p.addLine(to: pt(14.5, 7))
            p.move(to: pt(7, 7)); p.addLine(to: pt(8, 19.5)); p.addLine(to: pt(16, 19.5)); p.addLine(to: pt(17, 7))

        case "edit":
            p.move(to: pt(5, 19)); p.addLine(to: pt(8.5, 19)); p.addLine(to: pt(18, 9.5))
            p.addLine(to: pt(14.5, 6)); p.addLine(to: pt(5, 15.5)); p.closeSubpath()
            p.move(to: pt(13, 7.5)); p.addLine(to: pt(16.5, 11))

        case "check":
            p.move(to: pt(5, 12.5)); p.addLine(to: pt(9.5, 17)); p.addLine(to: pt(19, 7.5))

        case "swap":
            p.move(to: pt(7, 7)); p.addLine(to: pt(18, 7)); p.addLine(to: pt(15, 4))
            p.move(to: pt(17, 17)); p.addLine(to: pt(6, 17)); p.addLine(to: pt(9, 20))

        case "calendar":
            p.addRect(rc(4.5, 6, 15, 14))
            p.move(to: pt(4.5, 10)); p.addLine(to: pt(19.5, 10))
            p.move(to: pt(8.5, 4)); p.addLine(to: pt(8.5, 8))
            p.move(to: pt(15.5, 4)); p.addLine(to: pt(15.5, 8))

        case "backspace":
            p.move(to: pt(9, 6)); p.addLine(to: pt(19.5, 6)); p.addLine(to: pt(19.5, 18))
            p.addLine(to: pt(9, 18)); p.addLine(to: pt(4, 12)); p.closeSubpath()
            p.move(to: pt(12, 9.5)); p.addLine(to: pt(17, 14.5))
            p.move(to: pt(17, 9.5)); p.addLine(to: pt(12, 14.5))

        case "file":
            p.move(to: pt(6.5, 3.5)); p.addLine(to: pt(13.5, 3.5)); p.addLine(to: pt(17.5, 7.5))
            p.addLine(to: pt(17.5, 20.5)); p.addLine(to: pt(6.5, 20.5)); p.closeSubpath()
            p.move(to: pt(13.5, 3.5)); p.addLine(to: pt(13.5, 7.5)); p.addLine(to: pt(17.5, 7.5))
            p.move(to: pt(9, 12.5)); p.addLine(to: pt(15, 12.5))
            p.move(to: pt(9, 16)); p.addLine(to: pt(15, 16))

        case "print":
            p.move(to: pt(7, 9)); p.addLine(to: pt(7, 4)); p.addLine(to: pt(17, 4)); p.addLine(to: pt(17, 9))
            p.move(to: pt(5, 9)); p.addLine(to: pt(19, 9)); p.addLine(to: pt(19, 16)); p.addLine(to: pt(16, 16))
            p.move(to: pt(8, 16)); p.addLine(to: pt(5, 16)); p.addLine(to: pt(5, 9))
            p.addRect(rc(8, 13, 8, 7))

        case "coin":
            p.addEllipse(in: rc(4, 4, 16, 16))
            p.addEllipse(in: rc(8.5, 8.5, 7, 7))

        case "goldbar":
            p.move(to: pt(4.5, 17.5)); p.addLine(to: pt(7.5, 9.5)); p.addLine(to: pt(16.5, 9.5)); p.addLine(to: pt(19.5, 17.5)); p.closeSubpath()
            p.move(to: pt(9.5, 9.5)); p.addLine(to: pt(10.5, 6.5)); p.addLine(to: pt(13.5, 6.5)); p.addLine(to: pt(14.5, 9.5))

        case "banknote":
            p.addRect(rc(3, 7, 18, 10))
            p.addEllipse(in: rc(9.5, 9.5, 5, 5))
            p.move(to: pt(6, 10)); p.addLine(to: pt(6, 14))
            p.move(to: pt(18, 10)); p.addLine(to: pt(18, 14))

        case "crypto":
            p.move(to: pt(12, 3.5)); p.addLine(to: pt(19.5, 8)); p.addLine(to: pt(19.5, 16))
            p.addLine(to: pt(12, 20.5)); p.addLine(to: pt(4.5, 16)); p.addLine(to: pt(4.5, 8)); p.closeSubpath()
            p.move(to: pt(9.5, 9)); p.addLine(to: pt(13.5, 9))
            p.addArc(center: pt(13.5, 10.5), radius: 1.5 * s, startAngle: .degrees(-90), endAngle: .degrees(90), clockwise: false)
            p.addLine(to: pt(9.5, 12))
            p.move(to: pt(9.5, 12)); p.addLine(to: pt(14, 12))
            p.addArc(center: pt(14, 13.5), radius: 1.5 * s, startAngle: .degrees(-90), endAngle: .degrees(90), clockwise: false)
            p.addLine(to: pt(9.5, 15))
            p.move(to: pt(9.5, 9)); p.addLine(to: pt(9.5, 15))

        case "refresh":
            p.addArc(center: pt(12, 12), radius: 7 * s, startAngle: .degrees(0), endAngle: .degrees(315), clockwise: false)
            p.move(to: pt(19, 4.5)); p.addLine(to: pt(19, 8)); p.addLine(to: pt(15.5, 8))

        case "layers":
            p.move(to: pt(12, 3.5)); p.addLine(to: pt(3.5, 8)); p.addLine(to: pt(12, 12.5)); p.addLine(to: pt(20.5, 8)); p.closeSubpath()
            p.move(to: pt(3.5, 12.2)); p.addLine(to: pt(12, 16.7)); p.addLine(to: pt(20.5, 12.2))
            p.move(to: pt(3.5, 16.2)); p.addLine(to: pt(12, 20.7)); p.addLine(to: pt(20.5, 16.2))

        case "sparkles":
            p.move(to: pt(12, 3)); p.addLine(to: pt(13.9, 8.1)); p.addLine(to: pt(19, 10)); p.addLine(to: pt(13.9, 11.9))
            p.addLine(to: pt(12, 17)); p.addLine(to: pt(10.1, 11.9)); p.addLine(to: pt(5, 10)); p.addLine(to: pt(10.1, 8.1)); p.closeSubpath()
            p.move(to: pt(18.5, 16)); p.addLine(to: pt(19.4, 18.1)); p.addLine(to: pt(21.5, 19)); p.addLine(to: pt(19.4, 19.9))
            p.addLine(to: pt(18.5, 22)); p.addLine(to: pt(17.6, 19.9)); p.addLine(to: pt(15.5, 19)); p.addLine(to: pt(17.6, 18.1)); p.closeSubpath()

        default: // "other" 2x2 grid
            p.addRect(rc(5, 5, 5.5, 5.5))
            p.addRect(rc(13.5, 5, 5.5, 5.5))
            p.addRect(rc(5, 13.5, 5.5, 5.5))
            p.addRect(rc(13.5, 13.5, 5.5, 5.5))
        }

        return p
    }
}

// MARK: - AppIconView

/// Renders any FinanceWeb icon (`home`, `receipt`, `goldbar`, `coin`, `safe`, etc.) or iOS biometric SF Symbol (`faceid`, `touchid`).
public struct AppIconView: View {
    public let name: String
    public let size: CGFloat
    public let strokeWidth: CGFloat
    public let color: Color?

    public init(
        name: String,
        size: CGFloat = 20,
        strokeWidth: CGFloat = 1.8,
        color: Color? = nil
    ) {
        self.name = name
        self.size = size
        self.strokeWidth = strokeWidth
        self.color = color
    }

    public var body: some View {
        Group {
            if name == "faceid" || name == "touchid" {
                Image(systemName: name)
                    .resizable()
                    .scaledToFit()
                    .font(.system(size: size, weight: .regular))
                    .frame(width: size, height: size)
            } else {
                FinanceIconShape(name: name)
                    .stroke(
                        style: StrokeStyle(
                            lineWidth: strokeWidth,
                            lineCap: .round,
                            lineJoin: .round
                        )
                    )
                    .frame(width: size, height: size)
            }
        }
        .modifier(OptionalForegroundModifier(color: color))
    }
}

private struct OptionalForegroundModifier: ViewModifier {
    let color: Color?
    func body(content: Content) -> some View {
        if let color {
            content.foregroundColor(color)
        } else {
            content
        }
    }
}

// MARK: - Category & Asset Icon Matchers (js/icons.js)

public enum AppIcons {
    private static let faRules: [([String], String)] = [
        (["رستوران", "غذا", "کافه"], "bowl"),
        (["خوراک", "خواربار", "سوپر"], "cart"),
        (["حمل", "تاکسی", "بنزین", "خودرو"], "car"),
        (["اجاره", "مسکن", "خانه"], "house"),
        (["قبوض", "شارژ", "قبض"], "bolt"),
        (["درمان", "سلامت", "دارو", "پزشک"], "health"),
        (["پوشاک", "لباس"], "shirt"),
        (["آموزش", "کتاب", "کلاس"], "book"),
        (["تفریح", "سرگرمی", "سفر"], "fun"),
        (["خانواده", "فرزند"], "family"),
        (["موبایل", "اینترنت", "تلفن"], "phone"),
        (["تعمیر"], "wrench"),
        (["حقوق"], "wallet"),
        (["آزاد", "پروژه"], "briefcase"),
        (["پاداش", "هدیه"], "gift")
    ]

    private static let enRules: [([String], String)] = [
        (["restaurant", "dining", "cafe"], "bowl"),
        (["food", "grocer"], "cart"),
        (["transport", "taxi", "fuel", "car"], "car"),
        (["rent", "housing"], "house"),
        (["bill", "utilit"], "bolt"),
        (["health", "medic"], "health"),
        (["cloth"], "shirt"),
        (["educat"], "book"),
        (["entertain", "travel"], "fun"),
        (["family"], "family"),
        (["phone", "internet"], "phone"),
        (["repair"], "wrench"),
        (["salary"], "wallet"),
        (["freelance"], "briefcase"),
        (["bonus", "gift"], "gift")
    ]

    /// Exact port of `forCategory(nameFa, nameEn, kind)` in `js/icons.js`.
    /// Checks Persian keywords on `nameFa`, then English keywords on `nameFa` (in case renamed to English),
    /// then `nameEn` if `nameFa` is empty, falling back to `coins` (income) or `other` (expense).
    public static func forCategory(nameFa: String, nameEn: String = "", kind: TxKind = .expense) -> String {
        for (keys, icon) in faRules {
            if keys.contains(where: { nameFa.contains($0) }) { return icon }
        }
        let lowerFa = nameFa.lowercased()
        for (keys, icon) in enRules {
            if keys.contains(where: { lowerFa.contains($0) }) { return icon }
        }
        if nameFa.isEmpty {
            let lowerEn = nameEn.lowercased()
            for (keys, icon) in enRules {
                if keys.contains(where: { lowerEn.contains($0) }) { return icon }
            }
        }
        return kind == .income ? "coins" : "other"
    }

    /// Exact port of `forAsset(kind)` in `js/icons.js`.
    public static func forAsset(kind: AssetKind, marketKey: String? = nil) -> String {
        switch kind {
        case .bank:       return "bank"
        case .cash:       return "wallet"
        case .gold:       return "goldbar"
        case .coin:       return "coin"
        case .currency:   return "banknote"
        case .crypto:     return "crypto"
        case .property:   return "house"
        case .investment: return "chart"
        case .savings:    return "safe"
        case .other:      return "briefcase"
        }
    }

    public static func forMarketGroup(_ group: MarketGroup) -> String {
        switch group {
        case .gold:     return "goldbar"
        case .coin:     return "coin"
        case .currency: return "banknote"
        case .crypto:   return "crypto"
        }
    }
}

// MARK: - TintedIconBadge (`.chip`)

/// Circular tinted icon badge matching FinanceWeb's `.chip` component (automatically gets a 2pt
/// `#111111` border under the `.brutal` skin).
public struct TintedIconBadge: View {
    public let icon: String
    public let background: Color
    public let tint: Color
    public let size: CGFloat
    public let iconSize: CGFloat
    public let strokeWidth: CGFloat
    public let skin: AppSkin?

    public init(
        icon: String,
        background: Color,
        tint: Color,
        size: CGFloat = 34,
        iconSize: CGFloat = 16,
        strokeWidth: CGFloat = 1.9,
        skin: AppSkin? = nil
    ) {
        self.icon = icon
        self.background = background
        self.tint = tint
        self.size = size
        self.iconSize = iconSize
        self.strokeWidth = strokeWidth
        self.skin = skin
    }

    public var body: some View {
        ZStack {
            Circle()
                .fill(background)
                .overlay(
                    Circle()
                        .strokeBorder(
                            (skin?.isBrutal == true) ? Color(hex: "#111111") : .clear,
                            lineWidth: (skin?.isBrutal == true) ? 2 : 0
                        )
                )
            AppIconView(name: icon, size: iconSize, strokeWidth: strokeWidth, color: tint)
        }
        .frame(width: size, height: size)
    }
}
