import AppKit

enum AnnotationArrowHandle: CaseIterable {
    case start, control, end
}

/// Shared editable arrow geometry. The middle handle is an on-curve point;
/// the quadratic control point is an implementation detail, not a draggable knob.
struct AnnotationArrowGeometry {
    var start: CGPoint
    var control: CGPoint
    var end: CGPoint

    var midpoint: CGPoint {
        CGPoint(x: 0.25 * start.x + 0.5 * control.x + 0.25 * end.x,
                y: 0.25 * start.y + 0.5 * control.y + 0.25 * end.y)
    }

    var bounds: CGRect {
        let minX = min(start.x, control.x, end.x), minY = min(start.y, control.y, end.y)
        return CGRect(x: minX, y: minY, width: max(start.x, control.x, end.x) - minX, height: max(start.y, control.y, end.y) - minY)
    }

    var handles: [(AnnotationArrowHandle, CGPoint)] {
        [(.start, start), (.control, midpoint), (.end, end)]
    }

    // A control point on the segment still describes a straight stroke, even
    // after moving the middle handle along it or translating fractional points.
    private var isStraight: Bool {
        let dx = end.x - start.x, dy = end.y - start.y
        let length = hypot(dx, dy)
        let cx = control.x - start.x, cy = control.y - start.y
        guard length > 0 else { return control == start }
        let along = (cx * dx + cy * dy) / length
        return along >= 0 && along <= length && abs(cx * dy - cy * dx) <= 1e-6 * length
    }

    func updating(_ handle: AnnotationArrowHandle, to point: CGPoint) -> Self {
        var result = self
        switch handle {
        case .start: result.start = point
        case .control:
            result.control = CGPoint(x: 2 * point.x - 0.5 * (start.x + end.x),
                                     y: 2 * point.y - 0.5 * (start.y + end.y))
        case .end: result.end = point
        }
        if handle != .control && isStraight {
            result.control = CGPoint(x: (result.start.x + result.end.x) / 2,
                                     y: (result.start.y + result.end.y) / 2)
        }
        return result
    }

    func offsetBy(dx: CGFloat, dy: CGFloat) -> Self {
        Self(start: CGPoint(x: start.x + dx, y: start.y + dy),
             control: CGPoint(x: control.x + dx, y: control.y + dy),
             end: CGPoint(x: end.x + dx, y: end.y + dy))
    }

    func hitHandle(at point: CGPoint, magnification: CGFloat = 1) -> AnnotationArrowHandle? {
        // On short strokes the hit circles overlap. Prefer the closest knob.
        let distances = handles.map { (handle, anchor) in
            (handle, hypot(point.x - anchor.x, point.y - anchor.y))
        }
        guard let nearest = distances.min(by: { $0.1 < $1.1 }), nearest.1 <= 11 / magnification else { return nil }
        return nearest.0
    }

    func hit(at point: CGPoint, width: CGFloat, curved: Bool, magnification: CGFloat = 1, includesArrowhead: Bool = true) -> Bool {
        let slack = 10 / magnification
        let samples = AnnotationArrowRenderer.centerline(start: start, control: control, end: end, curved: curved)
        let tolerance = max(width, 0) + slack
        for (a, b) in zip(samples, samples.dropFirst()) {
            let dx = b.point.x - a.point.x, dy = b.point.y - a.point.y
            let lengthSquared = dx * dx + dy * dy
            let t = lengthSquared > 0
                ? max(0, min(1, ((point.x - a.point.x) * dx + (point.y - a.point.y) * dy) / lengthSquared))
                : 0
            if hypot(point.x - a.point.x - t * dx, point.y - a.point.y - t * dy) <= tolerance { return true }
        }
        guard includesArrowhead else { return false }
        let headReach = max(6, width * 2.4) + slack
        return hypot(point.x - end.x, point.y - end.y) <= headReach
    }

    static func drawHandle(at point: CGPoint, magnification: CGFloat = 1) {
        let radius = 5.5 / magnification
        let path = NSBezierPath(ovalIn: CGRect(x: point.x - radius, y: point.y - radius, width: radius * 2, height: radius * 2))
        NSColor.white.setFill()
        path.fill()
        NSColor.controlAccentColor.setStroke()
        path.lineWidth = 1.5 / magnification
        path.stroke()
    }
}
