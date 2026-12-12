import AppKit

@MainActor
enum OwlStatusImage {
    static let awake = make(eyesOpen: true, description: "Hold on")
    static let asleep = make(eyesOpen: false, description: HoldWording.noHold)

    private static func make(eyesOpen: Bool, description: String) -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            NSColor.black.set()

            let outline = NSBezierPath()
            outline.move(to: NSPoint(x: 9, y: 2))
            outline.curve(to: NSPoint(x: 2, y: 8),
                          controlPoint1: NSPoint(x: 5, y: 2), controlPoint2: NSPoint(x: 2, y: 4))
            outline.line(to: NSPoint(x: 2, y: 15.5))
            outline.line(to: NSPoint(x: 5.5, y: 13))
            outline.curve(to: NSPoint(x: 12.5, y: 13),
                          controlPoint1: NSPoint(x: 7.5, y: 14.5), controlPoint2: NSPoint(x: 10.5, y: 14.5))
            outline.line(to: NSPoint(x: 16, y: 15.5))
            outline.line(to: NSPoint(x: 16, y: 8))
            outline.curve(to: NSPoint(x: 9, y: 2),
                          controlPoint1: NSPoint(x: 16, y: 4), controlPoint2: NSPoint(x: 13, y: 2))
            outline.close()
            outline.lineWidth = 1.5
            outline.lineJoinStyle = .round
            outline.stroke()

            for x in [CGFloat(5.75), CGFloat(12.25)] {
                if eyesOpen {
                    NSBezierPath(ovalIn: NSRect(x: x - 1.4, y: 7.6, width: 2.8, height: 2.8)).fill()
                } else {
                    let eyelid = NSBezierPath()
                    eyelid.move(to: NSPoint(x: x - 1.55, y: 9.25))
                    eyelid.curve(to: NSPoint(x: x + 1.55, y: 9.25),
                                 controlPoint1: NSPoint(x: x - 0.9, y: 7.65),
                                 controlPoint2: NSPoint(x: x + 0.9, y: 7.65))
                    eyelid.lineWidth = 1.35
                    eyelid.lineCapStyle = .round
                    eyelid.stroke()
                }
            }

            let beak = NSBezierPath()
            beak.move(to: NSPoint(x: 7.8, y: 6.75))
            beak.line(to: NSPoint(x: 10.2, y: 6.75))
            beak.line(to: NSPoint(x: 9, y: 5))
            beak.close()
            beak.fill()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = description
        return image
    }
}
