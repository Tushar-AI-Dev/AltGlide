import Foundation

struct Point2: Equatable, Sendable {
    let x: Double
    let y: Double

    func distance(to other: Point2) -> Double {
        let dx = x - other.x
        let dy = y - other.y
        return (dx * dx + dy * dy).squareRoot()
    }
}

/// Recognizes Alt/Option + single-finger trackpad gestures using normalized
/// coordinates where (0, 0) is top-left and (1, 1) is bottom-right.
final class Stroke {
    enum Zone {
        case top, volume, brightness, seek, center

        var actionName: String {
            switch self {
            case .volume: return "Volume"
            case .brightness: return "Brightness"
            case .seek: return "Seek"
            case .top, .center: return ""
            }
        }
    }

    private var points: [Point2] = []
    private let side: Zone
    private var zone: Zone
    private var anchor: Double
    private var moved = false

    private(set) var slot: Int = -1

    private static func button(at x: Double) -> Int {
        min(max(Int(5.0 * x), 0), 4)
    }

    init(x: Double, y: Double) {
        side = x < 0.18 ? .brightness : (x > 0.82 ? .volume : .center)
        zone = y < 0.16 ? .top : (y > 0.84 ? .seek : side)
        if zone == .top {
            slot = Self.button(at: x)
        }
        points.append(Point2(x: x, y: y))
        anchor = zone == .seek ? x : y
    }

    func move(x: Double, y: Double) -> (action: String, steps: Int) {
        let start = points[0]
        let dx = abs(x - start.x)
        let dy = abs(y - start.y)

        if side != .center && !moved && (zone == .top || zone == .seek) && dy >= 0.025 && dy > dx {
            zone = side
            slot = -1
            anchor = start.y
        }

        switch zone {
        case .top:
            moved = moved || dx > 0.04
            if y > 0.22 {
                slot = -1
            } else if slot < 0 || x < Double(slot) * 0.2 - 0.009 || x > Double(slot + 1) * 0.2 + 0.009 {
                slot = Self.button(at: x)
            }
        case .center:
            if points.count < 2048, let last = points.last, last.distance(to: Point2(x: x, y: y)) > 0.01 {
                points.append(Point2(x: x, y: y))
            }
        case .seek, .volume, .brightness:
            let isSeek = zone == .seek
            let delta = isSeek ? (x - anchor) : (anchor - y)
            let step = isSeek ? 0.09 : 0.045
            let first = moved ? step : (isSeek ? 0.06 : 0.025)
            if abs(delta) >= first {
                moved = true
                let count = 1 + Int((abs(delta) - first) / step)
                let sign = delta >= 0 ? 1.0 : -1.0
                anchor += (isSeek ? 1.0 : -1.0) * sign * (first + Double(count - 1) * step)
                return (zone.actionName, Int(sign) * count)
            }
        }

        return ("", 0)
    }

    func finish() -> String {
        if slot >= 0 {
            return "Button\(slot)"
        }
        guard zone == .center, points.count >= 3 else {
            return ""
        }

        let a = points[0]
        let b = points[points.count - 1]
        guard let minX = points.map(\.x).min(),
              let maxX = points.map(\.x).max(),
              let minY = points.map(\.y).min(),
              let maxY = points.map(\.y).max() else {
            return ""
        }

        let w = maxX - minX
        let h = maxY - minY
        if min(w, h) < 0.22 {
            return ""
        }

        var area = 0.0
        for i in 0..<points.count {
            let u = points[i]
            let v = points[(i + 1) % points.count]
            area += u.x * v.y - u.y * v.x
        }
        if a.distance(to: b) < 0.16 && abs(area) > 0.95 * w * h {
            return "Circle"
        }

        if abs(a.x - b.x) > 0.8 * w && abs(a.y - b.y) < 0.35 * h {
            let tips: [Point2] = [
                points.max(by: { $0.y < $1.y }),
                points.min(by: { $0.y < $1.y })
            ].compactMap { $0 }

            let midX = (a.x + b.x) / 2.0
            for tip in tips {
                if abs(tip.x - midX) < 0.24 * w && abs(tip.y - a.y) > 0.65 * h {
                    return tip.y > a.y ? "V" : "Caret"
                }
            }
        }

        return ""
    }
}
