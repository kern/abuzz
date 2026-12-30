import AppKit

/// Abuzz's mark: a loudspeaker. Solid and buzzing when playing, outline when not,
/// and a dot beside it while waiting for your speakers.
enum SpeakerIcon {
    enum State { case off, waiting, playing }

    static func menuBar(_ state: State) -> NSImage {
        let image = NSImage(size: NSSize(width: 20, height: 18), flipped: false) { _ in
            draw(state, color: .black)
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = switch state {
        case .off: "Abuzz: off"
        case .waiting: "Abuzz: on, waiting"
        case .playing: "Abuzz: on"
        }
        return image
    }

    /// Draws in a 20 x 18 canvas.
    static func draw(_ state: State, color: NSColor) {
        color.set()
        let tweeter = NSRect(x: 8.9, y: 11.7, width: 2.2, height: 2.2)
        let woofer = NSRect(x: 7.6, y: 4.4, width: 4.8, height: 4.8)
        if state == .playing {
            // Solid cabinet with the cones cut out, and a dot in the larger one.
            let cabinet = NSBezierPath(roundedRect: NSRect(x: 5, y: 1.5, width: 10, height: 15), xRadius: 2.75, yRadius: 2.75)
            cabinet.appendOval(in: tweeter)
            cabinet.appendOval(in: woofer)
            cabinet.appendOval(in: woofer.insetBy(dx: 1.5, dy: 1.5))
            cabinet.windingRule = .evenOdd
            cabinet.fill()

            let waves = NSBezierPath()
            for (center, start) in [(13.2, -38.0), (6.8, 142.0)] {
                let arc = NSBezierPath()
                arc.appendArc(withCenter: NSPoint(x: center, y: 9), radius: 5, startAngle: start, endAngle: start + 76)
                waves.append(arc)
            }
            waves.lineWidth = 1.5
            waves.lineCapStyle = .round
            waves.stroke()
        } else {
            let lines = NSBezierPath(roundedRect: NSRect(x: 5.75, y: 2.25, width: 8.5, height: 13.5), xRadius: 2, yRadius: 2)
            lines.appendOval(in: woofer.insetBy(dx: 0.4, dy: 0.4))
            lines.lineWidth = 1.5
            lines.stroke()
            NSBezierPath(ovalIn: tweeter).fill()
            if state == .waiting { NSBezierPath(ovalIn: NSRect(x: 16.2, y: 1, width: 3.2, height: 3.2)).fill() }
        }
    }
}
