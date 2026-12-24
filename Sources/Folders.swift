import AppKit
import CoreServices

private final class Folders {
  static let shared = Folders()
  let fm = FileManager.default
  let worker = DispatchQueue(label: "io.github.zhikai-zhang.jock-bear.folders", qos: .utility)
  let home: URL, cloud: URL, base: URL, library: URL
  var desktop: URL { home.appendingPathComponent("Desktop") }
  var desktopSource: DispatchSourceFileSystemObject?
  var refreshItem: DispatchWorkItem?
  var stream: FSEventStreamRef?
  var pending = Set<String>()
  var scheduled = false
  var designs = [[String]]()
  var blue = false
  var generation = 0
  let lock = NSLock()
  let excluded: Set<String> = [
    "Library", "Applications", "miniforge3", "plugins", "Creative Cloud Files",
    "Geneious 2024.0 Data", "Documents/Adobe", "Documents/JBrowse", "Documents/deepseek-harness",
    "Movies/Final Cut Backups.localized", "Movies/Motion Templates.localized", "Movies/TV",
    "Music/Music", "Pictures/Photo Booth图库",
  ]
  let special: Set<String> = [
    "Desktop", "Documents", "Downloads", "Movies", "Music", "Pictures", "Public",
  ]
  let skip: Set<String> = [
    "node_modules", "__pycache__", "venv", "site-packages", "Pods", "DerivedData", "vendor", "envs",
    "bower_components",
  ]
  init() {
    #if TEST
      home = URL(fileURLWithPath: fm.currentDirectoryPath + "/fixture2")
      library = URL(
        fileURLWithPath: fm.currentDirectoryPath + "/package/Contents/Resources/FolderIcons")
    #else
      home = fm.homeDirectoryForCurrentUser
      library = Bundle.main.resourceURL!.appendingPathComponent("FolderIcons")
    #endif
    cloud = home.appendingPathComponent("Library/Mobile Documents/com~apple~CloudDocs")
    base = home.appendingPathComponent("Library/Application Support/Jock Bear/FolderIcons")
  }
  func ok(_ u: URL) -> Bool {
    let p = u.path
    guard let root = [cloud, home].first(where: { p.hasPrefix($0.path + "/") }) else {
      return false
    }
    let rel = String(p.dropFirst(root.path.count + 1))
    if excluded.contains(rel) || skip.contains(u.lastPathComponent)
      || u.lastPathComponent.hasPrefix(".")
      || (rel.hasPrefix("Documents/Codex/")
        && ["work", "tmp", "scratch"].contains(u.lastPathComponent))
    {
      return false
    }
    guard
      let v = try? u.resourceValues(forKeys: [
        .isDirectoryKey, .isHiddenKey, .isSymbolicLinkKey, .isPackageKey, .isVolumeKey,
      ]), v.isDirectory == true, v.isHidden != true, v.isSymbolicLink != true, v.isPackage != true,
      v.isVolume != true
    else { return false }
    return ![".git", ".hg", "pyvenv.cfg", "conda-meta", "package.json"].contains {
      fm.fileExists(atPath: p + "/" + $0)
    }
  }
  func allowed(_ p: String) -> Bool {
    guard let root = [cloud, home].first(where: { p.hasPrefix($0.path + "/") }) else {
      return false
    }
    var u = root
    for c in p.dropFirst(root.path.count + 1).split(separator: "/") {
      u = u.appendingPathComponent(String(c))
      if !ok(u) { return false }
    }
    return true
  }
  func refreshDesktop() {
    refreshItem?.cancel()
    let item = DispatchWorkItem { [weak self] in
      guard let self = self, self.desktopSource != nil else { return }
      self.scan(false, [], true)
    }
    refreshItem = item
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.12, execute: item)
  }
  func observe() {
    let fd = open(desktop.path, O_EVTONLY)
    if fd >= 0 {
      let d = DispatchSource.makeFileSystemObjectSource(
        fileDescriptor: fd, eventMask: [.write, .rename, .delete], queue: .main)
      d.setCancelHandler { close(fd) }
      d.setEventHandler { [weak self] in self?.refreshDesktop() }
      desktopSource = d
      d.resume()
    }
    let flags =
      kFSEventStreamCreateFlagUseCFTypes | kFSEventStreamCreateFlagFileEvents
      | kFSEventStreamCreateFlagIgnoreSelf
    stream = FSEventStreamCreate(
      nil,
      { _, _, n, raw, f, _ in
        let paths = unsafeBitCast(raw, to: NSArray.self)
        let obj = Folders.shared
        for i in 0..<n {
          let flags = Int(f[i])
          if flags & kFSEventStreamEventFlagMustScanSubDirs != 0 {
            obj.enqueue("")
          } else if flags & kFSEventStreamEventFlagItemIsDir != 0
            && flags & (kFSEventStreamEventFlagItemCreated | kFSEventStreamEventFlagItemRenamed)
              != 0,
            let p = paths[i] as? String, !p.contains("/."),
            !p.hasPrefix(obj.home.path + "/Library/") || p.hasPrefix(obj.cloud.path + "/")
          {
            obj.enqueue(p)
          }
        }
      }, nil, [home.path] as CFArray, FSEventStreamEventId(kFSEventStreamEventIdSinceNow), 0.35,
      FSEventStreamCreateFlags(flags))
    if let s = stream {
      FSEventStreamSetDispatchQueue(s, .main)
      if !FSEventStreamStart(s) {
        FSEventStreamInvalidate(s)
        FSEventStreamRelease(s)
        stream = nil
      }
    }
  }
  func enqueue(_ path: String) {
    pending.insert(path)
    if scheduled { return }
    scheduled = true
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
      self.scheduled = false
      let paths = self.pending
      self.pending.removeAll()
      if self.stream != nil && !paths.isEmpty { self.scan(false, paths.contains("") ? [] : paths) }
    }
  }
  func set(_ action: Int32) {
    if action >= 2 { UserDefaults.standard.set(action == 3, forKey: "BlueFolders") }
    if action < 2 {
      lock.lock()
      generation += 1
      lock.unlock()
      if let s = stream {
        FSEventStreamStop(s)
        FSEventStreamInvalidate(s)
        FSEventStreamRelease(s)
        stream = nil
      }
      desktopSource?.cancel()
      desktopSource = nil
      refreshItem?.cancel()
      pending.removeAll()
      if action == 0 {
        report("自动换图标已关闭", false, generation)
        return
      }
      observe()
      scan(false, [], true)
    }
    scan(action >= 2, [])
  }
  func active(_ g: Int) -> Bool {
    lock.lock()
    defer { lock.unlock() }
    return g == generation
  }
  func report(_ msg: String, _ busy: Bool, _ g: Int) {
    DispatchQueue.main.async {
      guard g == self.generation else { return }
      let mode = UserDefaults.standard.bool(forKey: "BlueFolders") ? "全蓝" : "彩色"
      let t =
        self.stream == nil && UserDefaults.standard.bool(forKey: "FolderOn")
        ? "监听未启动 · " + msg : "桌面" + mode + " · " + msg
      NotificationCenter.default.post(
        name: .init("FolderStatus"), object: t, userInfo: ["busy": busy])
      #if TEST
        print(t)
      #endif
    }
  }
  func load(_ next: Bool) throws {
    if next == blue && !designs.isEmpty { return }
    let dir = next ? "Blue" : "Mix"
    let pics = try fm.contentsOfDirectory(
      at: library.appendingPathComponent(dir), includingPropertiesForKeys: nil
    ).filter { $0.pathExtension == "png" }.map { dir + "/" + $0.lastPathComponent }.sorted()
    guard pics.count == (next ? 24 : 576) else { throw CocoaError(.fileReadCorruptFile) }
    designs = stride(from: 0, to: pics.count, by: 24).map { Array(pics[$0..<($0 + 24)]) }
    blue = next
  }
  func paint(_ pic: String, _ u: URL) -> Bool {
    guard let im = NSImage(contentsOf: library.appendingPathComponent(pic)), im.isValid else {
      return false
    }
    let canvas = NSImage(size: NSSize(width: 256, height: 256))
    canvas.lockFocus()
    NSGraphicsContext.current?.imageInterpolation = .high
    im.draw(in: NSRect(x: 0, y: 21.5, width: 256, height: 213))
    canvas.unlockFocus()
    return NSWorkspace.shared.setIcon(canvas, forFile: u.path, options: [])
  }
  func scan(_ force: Bool, _ paths: Set<String>, _ quick: Bool = false) {
    let g = generation
    worker.async {
      guard self.active(g) else { return }
      let roots =
        force || quick
        ? [self.desktop]
        : paths.isEmpty
          ? [self.home, self.cloud]
          : paths.filter { self.allowed($0) }.map { URL(fileURLWithPath: $0) }
      if roots.isEmpty { return }
      do { try self.apply(roots, force, g, paths.isEmpty, quick) } catch {
        self.report("无法读取图库或保存记录", false, g)
      }
    }
  }
  func apply(_ roots: [URL], _ force: Bool, _ g: Int, _ full: Bool, _ quick: Bool) throws {
    let desktopBlue = UserDefaults.standard.bool(forKey: "BlueFolders")
    if (force || quick) && !ok(desktop) {
      report("无法访问桌面", false, g)
      return
    }
    try fm.createDirectory(at: base, withIntermediateDirectories: true)
    let state = base.appendingPathComponent("assignments.json")
    var records =
      fm.fileExists(atPath: state.path)
      ? try JSONDecoder().decode([String: String].self, from: Data(contentsOf: state)) : [:]
    var count = 0
    var fail = 0
    var seen = Set<String>()
    func save() throws { try JSONEncoder().encode(records).write(to: state, options: .atomic) }
    if full && !quick { report(force ? "正在切换桌面…" : "正在检查各级文件夹…", true, g) }
    func walk(_ parent: URL, _ include: Bool = false) throws {
      if !active(g) { return }
      if parent == cloud && !fm.fileExists(atPath: parent.path) { return }
      let list: [URL]
      if include {
        list = [parent]
      } else {
        do {
          list = try fm.contentsOfDirectory(
            at: parent,
            includingPropertiesForKeys: [
              .isDirectoryKey, .isHiddenKey, .isSymbolicLinkKey, .isPackageKey, .isVolumeKey,
            ], options: .skipsHiddenFiles)
        } catch {
          fail += 1
          return
        }
      }
      let onDesktop =
        (include ? parent.deletingLastPathComponent().path : parent.path) == desktop.path
      try load(onDesktop && desktopBlue)
      var colors = designs.indices.shuffled()
      var poses = Array(0..<24).shuffled()
      var children = [URL]()
      for u in list {
        if !active(g) { return }
        guard ok(u), let a = try? fm.attributesOfItem(atPath: u.path),
          a[.type] as? FileAttributeType == .typeDirectory,
          let inode = a[.systemFileNumber] as? NSNumber, let created = a[.creationDate] as? Date
        else { continue }
        let key = "\(inode)-\(Int(created.timeIntervalSince1970))"
        guard seen.insert(key).inserted else { continue }
        children.append(u)
        if special.contains(u.lastPathComponent) && u.deletingLastPathComponent().path == home.path
        {
          continue
        }
        let icon = u.appendingPathComponent("Icon\r")
        let old = records[key]
        if !force && old != nil && fm.fileExists(atPath: icon.path) { continue }
        if let attr = try? fm.attributesOfItem(atPath: icon.path) {
          guard attr[.type] as? FileAttributeType == .typeRegular,
            (attr[.size] as? NSNumber)?.intValue == 0
          else {
            fail += 1
            continue
          }
          if old == nil {
            let dest = base.appendingPathComponent("Originals/" + key)
            do {
              try fm.createDirectory(at: dest, withIntermediateDirectories: true)
              let copy = dest.appendingPathComponent("Icon\r")
              if !fm.fileExists(atPath: copy.path) { try fm.copyItem(at: icon, to: copy) }
              guard
                try Data(contentsOf: URL(fileURLWithPath: icon.path + "/..namedfork/rsrc"))
                  == Data(contentsOf: URL(fileURLWithPath: copy.path + "/..namedfork/rsrc"))
              else {
                fail += 1
                continue
              }
            } catch {
              fail += 1
              continue
            }
          }
        }
        if colors.isEmpty { colors = designs.indices.shuffled() }
        if poses.isEmpty { poses = Array(0..<24).shuffled() }
        let color = colors.removeLast()
        if designs[color][poses.last!] == old {
          if poses.count > 1 {
            poses.swapAt(0, poses.count - 1)
          } else {
            poses = Array(0..<24).filter { designs[color][$0] != old }.shuffled()
          }
        }
        let pic = designs[color][poses.removeLast()]
        guard u.resolvingSymlinksInPath().path == u.path else {
          fail += 1
          continue
        }
        if autoreleasepool(invoking: { paint(pic, u) }) {
          DispatchQueue.main.async { NSWorkspace.shared.noteFileSystemChanged(u.path) }
          records[key] = pic
          count += 1
          if count % 10 == 0 {
            try save()
            report("已更新 \(count) 个文件夹…", true, g)
          }
        } else {
          fail += 1
        }
      }
      if force || quick { return }
      for child in children {
        if !active(g) { return }
        try walk(child)
      }
    }
    for r in roots { try walk(r, !full) }
    if count > 0 { try save() }
    if (full && !quick) || count > 0 || fail > 0 {
      let s = count == 0 ? "已检查 \(seen.count) 个目录" : "已更新 \(count) 个文件夹"
      report(s + (fail > 0 ? " · \(fail) 项未处理" : ""), false, g)
    }
  }
}
@_cdecl("setFolders") public func setFolders(_ action: Int32) { Folders.shared.set(action) }
