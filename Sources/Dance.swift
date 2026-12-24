import Cocoa
import QuartzCore

class Bear: NSObject {
  let window = NSWindow(
    contentRect: .zero, styleMask: .borderless, backing: .buffered, defer: false)
  let sprite = CALayer()
  var factor: CGFloat = 1
  let start = CACurrentMediaTime()
  var front = false, paused = false, asleep = false
  let shapes = [CAShapeLayer(), CAShapeLayer()]
  var curves = [[CGPath](), [CGPath]()]
  var ink = CGRect.null
  func loadCurves() {
    let file = Bundle.main.url(forResource: "paths", withExtension: "bin")!
    let data = try! Data(contentsOf: file)
    data.withUnsafeBytes { (bytes: UnsafeRawBufferPointer) in
      var offset = 0
      func next() -> UInt32 {
        defer { offset += 4 }
        return bytes.loadUnaligned(fromByteOffset: offset, as: UInt32.self)
      }
      func val() -> CGFloat { CGFloat(Float(bitPattern: next())) }
      for _ in 0..<668 {
        for layer in 0..<2 {
          let path = CGMutablePath()
          for _ in 0..<Int(next()) {
            let n = Int(next())
            var pts = [CGPoint]()
            for _ in 0..<n { pts.append(CGPoint(x: val(), y: 408 - val())) }
            func mid(_ i: Int) -> CGPoint {
              let a = pts[i]
              let b = pts[(i + 1) % n]
              return CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2)
            }
            path.move(to: mid(n - 1))
            for i in 0..<n { path.addQuadCurve(to: mid(i), control: pts[i]) }
            path.closeSubpath()
          }
          ink = ink.union(path.boundingBox)
          curves[layer].append(path)
        }
      }
      precondition(offset == bytes.count)
    }
    for (i, shape) in shapes.enumerated() {
      shape.fillRule = .evenOdd
      shape.fillColor =
        i == 0
        ? CGColor(red: 0.176, green: 0.149, blue: 0.169, alpha: 1) : CGColor(gray: 0.996, alpha: 1)
      shape.bounds = CGRect(x: 0, y: 0, width: 352, height: 408)
      shape.path = curves[i][0]
      sprite.addSublayer(shape)
    }
  }
  override init() {
    super.init()
    loadCurves()
    window.isOpaque = false
    window.backgroundColor = .clear
    window.hasShadow = false
    window.ignoresMouseEvents = true
    window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
    let view = NSView()
    view.layer = CALayer()
    view.wantsLayer = true
    window.contentView = view
    view.layer!.addSublayer(sprite)
    NotificationCenter.default.addObserver(
      self, selector: #selector(layout), name: NSApplication.didChangeScreenParametersNotification,
      object: nil)
    for name in [NSWorkspace.screensDidSleepNotification, NSWorkspace.screensDidWakeNotification] {
      NSWorkspace.shared.notificationCenter.addObserver(
        self, selector: #selector(power(_:)), name: name, object: nil)
    }
  }
  @objc func power(_ note: Notification) {
    asleep = note.name == NSWorkspace.screensDidSleepNotification
    layout()
  }
  var generation = 0
  func roam(_ bounds: CGRect, _ speed: CGFloat, _ token: Int) {
    guard generation == token, !paused, !asleep else { return }
    let origin = sprite.position
    var target = origin
    let diagonal = hypot(bounds.width, bounds.height)
    guard diagonal > 1 else { return }
    for _ in 0..<16 {
      target = CGPoint(
        x: CGFloat.random(in: bounds.minX...bounds.maxX),
        y: CGFloat.random(in: bounds.minY...bounds.maxY))
      if hypot(target.x - origin.x, target.y - origin.y) > diagonal * 0.22 { break }
    }
    let distance = hypot(target.x - origin.x, target.y - origin.y)
    let flight = CABasicAnimation(keyPath: "position")
    flight.fromValue = NSValue(point: origin)
    flight.toValue = NSValue(point: target)
    flight.duration = max(1.4, Double(distance / speed))
    flight.timingFunction = CAMediaTimingFunction(controlPoints: 0.32, 0.02, 0.68, 0.98)
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    CATransaction.setCompletionBlock { [weak self] in
      DispatchQueue.main.async { self?.roam(bounds, speed, token) }
    }
    sprite.position = target
    sprite.add(flight, forKey: "move")
    CATransaction.commit()
  }
  @objc func layout() {
    generation += 1
    let random = UserDefaults.standard.bool(forKey: "RandomDance")
    let previous = sprite.presentation()?.position

    sprite.removeAllAnimations()
    if paused || asleep { shapes.forEach { $0.removeAllAnimations() } }
    guard !paused && !asleep, let screen = NSScreen.screens.first else {
      window.orderOut(nil)
      return
    }
    let rect = screen.visibleFrame
    // Ignore transparent padding at large sizes. Fit the union of all poses.
    let requested: CGFloat = 0.88 * factor
    let scale = min(
      requested, 2 * max(1, rect.height - 4) / ink.height, 2 * max(1, rect.width - 4) / ink.width)
    let bottom = (204 - ink.minY) * scale / 2 + 2
    let top = rect.height - (ink.maxY - 204) * scale / 2 - 2
    let left = (176 - ink.minX) * scale / 2 + 2
    let right = rect.width - (ink.maxX - 176) * scale / 2 - 2
    let w = 176 * scale
    let h = 204 * scale
    window.level =
      front ? .floating : NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopWindow)) + 1)
    window.setFrame(
      NSRect(
        x: rect.minX, y: rect.minY, width: rect.width,
        height: random ? rect.height : min(rect.height, h + 8 * scale)), display: true)
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    sprite.bounds = CGRect(x: 0, y: 0, width: w, height: h)
    sprite.position = CGPoint(x: -w / 2, y: min(top, h / 2 + 8 * scale))
    let duration = Double(curves[0].count) / 60
    for (i, shape) in shapes.enumerated() {
      shape.position = CGPoint(x: w / 2, y: h / 2)
      shape.contentsScale = screen.backingScaleFactor * max(1, scale / 2)
      shape.setAffineTransform(CGAffineTransform(scaleX: scale / 2, y: scale / 2))
      if shape.animation(forKey: "dance") == nil {
        let dance = CAKeyframeAnimation(keyPath: "path")
        dance.calculationMode = .discrete
        dance.values = curves[i]
        dance.duration = duration
        dance.beginTime = start
        dance.repeatCount = .infinity
        shape.add(dance, forKey: "dance")
      }
    }
    let move = CABasicAnimation(keyPath: "position.x")
    move.fromValue = -w / 2
    move.toValue = rect.width + w / 2
    move.timingFunction = CAMediaTimingFunction(name: .linear)
    move.duration = duration * 3
    move.beginTime = start
    move.repeatCount = .infinity

    if random {
      let x = rect.width >= w ? w / 2 : left
      let y = rect.height >= h ? h / 2 : bottom
      let limits = CGRect(
        x: x, y: y, width: max(0, (rect.width >= w ? rect.width - x : right) - x),
        height: max(0, (rect.height >= h ? rect.height - y : top) - y))
      let old = previous ?? CGPoint(x: limits.midX, y: limits.minY)
      sprite.position = CGPoint(
        x: min(limits.maxX, max(limits.minX, old.x)), y: min(limits.maxY, max(limits.minY, old.y)))
      roam(limits, (rect.width + w) / CGFloat(move.duration), generation)
    } else {
      sprite.add(move, forKey: "move")
    }
    CATransaction.commit()
    window.orderFrontRegardless()
  }
}

private var bear: Bear?
@_cdecl("setDance")
public func setDance(_ active: Int32, _ big: Int32, _ top: Int32) {
  if active == 0 {
    bear?.paused = true
    bear?.layout()
    bear = nil
    return
  }
  if bear == nil { bear = Bear() }
  bear?.factor = CGFloat(big) / 100
  bear?.front = top != 0
  bear?.layout()
}
