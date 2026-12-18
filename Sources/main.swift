import AppKit
import Foundation

enum ShelfKind: String, Codable {
    case file
    case url
    case text
}

struct ShelfItem: Codable, Equatable {
    let id: String
    let kind: ShelfKind
    let value: String
    let name: String
}

struct ItemStore {
    private(set) var items: [ShelfItem]
    let storageURL: URL

    init(storageURL: URL? = nil) {
        self.storageURL = storageURL ?? ItemStore.defaultStorageURL()
        if let data = try? Data(contentsOf: self.storageURL),
           let saved = try? JSONDecoder().decode([ShelfItem].self, from: data) {
            items = saved
        } else {
            items = []
        }
    }

    mutating func add(_ item: ShelfItem) -> Bool {
        guard !items.contains(where: { $0.kind == item.kind && $0.value == item.value }) else { return false }
        items.append(item)
        save()
        return true
    }

    mutating func remove(id: String) -> Bool {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return false }
        items.remove(at: index)
        save()
        return true
    }

    mutating func clear() {
        items.removeAll()
        save()
    }

    func save() {
        do {
            try FileManager.default.createDirectory(at: storageURL.deletingLastPathComponent(),
                                                    withIntermediateDirectories: true)
            let data = try JSONEncoder().encode(items)
            try data.write(to: storageURL, options: .atomic)
        } catch {
            NSLog("Shelf could not save items: \(error.localizedDescription)")
        }
    }

    static func defaultStorageURL() -> URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return appSupport.appendingPathComponent("Shelf/items.json")
    }
}

func itemForPasteboard(_ pasteboard: NSPasteboard) -> ShelfItem? {
    if let urls = pasteboard.readObjects(forClasses: [NSURL.self], options: nil) as? [URL],
       let url = urls.first {
        let kind: ShelfKind = url.isFileURL ? .file : .url
        let name = url.isFileURL ? url.lastPathComponent : url.absoluteString
        return ShelfItem(id: UUID().uuidString, kind: kind, value: url.path, name: name)
    }
    if let text = pasteboard.string(forType: .string), !text.isEmpty {
        let name = text.count > 40 ? String(text.prefix(40)) + "..." : text
        return ShelfItem(id: UUID().uuidString, kind: text.lowercased().hasPrefix("http") ? .url : .text,
                         value: text, name: name)
    }
    return nil
}

private final class DropView: NSView {
    var onDropItem: ((ShelfItem) -> Void)?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        registerForDraggedTypes([.fileURL, .URL, .string])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        .copy
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        guard let item = itemForPasteboard(sender.draggingPasteboard) else { return false }
        onDropItem?(item)
        return true
    }
}

private final class DragView: NSView, NSDraggingSource {
    let item: ShelfItem
    private let label = NSTextField(labelWithString: "")

    init(item: ShelfItem) {
        self.item = item
        super.init(frame: .zero)
        wantsLayer = true
        layer?.cornerRadius = 6
        layer?.backgroundColor = NSColor.controlBackgroundColor.cgColor
        label.stringValue = item.name
        label.lineBreakMode = .byTruncatingMiddle
        label.translatesAutoresizingMaskIntoConstraints = false
        addSubview(label)
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
            label.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -10),
            label.topAnchor.constraint(equalTo: topAnchor, constant: 8),
            label.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -8)
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func mouseDown(with event: NSEvent) {
        let pasteboardWriter: NSPasteboardWriting
        switch item.kind {
        case .file:
            pasteboardWriter = NSURL(fileURLWithPath: item.value)
        case .url:
            pasteboardWriter = NSURL(string: item.value) ?? item.value as NSString
        case .text:
            pasteboardWriter = item.value as NSString
        }
        let draggingItem = NSDraggingItem(pasteboardWriter: pasteboardWriter)
        draggingItem.draggingFrame = bounds
        beginDraggingSession(with: [draggingItem], event: event, source: self)
    }

    func draggingSession(_ session: NSDraggingSession,
                         sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation {
        .copy
    }
}

@MainActor
final class ShelfPanelController: NSObject {
    private let panel: NSPanel
    private let stack = NSStackView()
    private var store = ItemStore()

    override init() {
        panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 320, height: 260),
                        styleMask: [.titled, .closable, .resizable, .utilityWindow],
                        backing: .buffered, defer: false)
        super.init()
        panel.title = "Shelf"
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.becomesKeyOnlyIfNeeded = true

        let root = DropView(frame: panel.contentView!.bounds)
        root.translatesAutoresizingMaskIntoConstraints = false
        root.wantsLayer = true
        root.layer?.backgroundColor = NSColor.windowBackgroundColor.cgColor
        panel.contentView = root

        let scroll = NSScrollView()
        scroll.hasVerticalScroller = true
        scroll.drawsBackground = false
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.distribution = .fill
        stack.spacing = 6
        stack.edgeInsets = NSEdgeInsets(top: 10, left: 10, bottom: 10, right: 10)
        scroll.documentView = stack
        scroll.translatesAutoresizingMaskIntoConstraints = false

        let clear = NSButton(title: "Clear Shelf", target: self, action: #selector(clearShelf))
        clear.bezelStyle = .rounded
        clear.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(scroll)
        root.addSubview(clear)
        root.onDropItem = { [weak self] item in self?.addItem(item) }

        NSLayoutConstraint.activate([
            scroll.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            scroll.topAnchor.constraint(equalTo: root.topAnchor),
            scroll.bottomAnchor.constraint(equalTo: clear.topAnchor, constant: -8),
            clear.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 10),
            clear.bottomAnchor.constraint(equalTo: root.bottomAnchor, constant: -10)
        ])
        rebuild()
    }

    func show() {
        if !panel.isVisible {
            if let screen = NSScreen.main {
                let x = screen.visibleFrame.midX - panel.frame.width / 2
                let y = screen.visibleFrame.midY - panel.frame.height / 2
                panel.setFrameOrigin(NSPoint(x: x, y: y))
            }
        }
        panel.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func toggle() {
        panel.isVisible ? panel.orderOut(nil) : show()
    }

    func clear() {
        store.clear()
        rebuild()
    }

    private func addItem(_ item: ShelfItem) {
        if store.add(item) { rebuild() }
    }

    @objc private func clearShelf() {
        store.clear()
        rebuild()
    }

    private func rebuild() {
        stack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        for item in store.items.reversed() {
            let row = NSStackView()
            row.orientation = .horizontal
            row.spacing = 6
            let dragView = DragView(item: item)
            dragView.widthAnchor.constraint(equalToConstant: 250).isActive = true
            let remove = NSButton(title: "x", target: self, action: #selector(removeItem(_:)))
            remove.bezelStyle = .smallSquare
            remove.tag = stack.arrangedSubviews.count
            remove.identifier = NSUserInterfaceItemIdentifier(item.id)
            row.addArrangedSubview(dragView)
            row.addArrangedSubview(remove)
            stack.addArrangedSubview(row)
        }
        stack.layoutSubtreeIfNeeded()
    }

    @objc private func removeItem(_ sender: NSButton) {
        guard let id = sender.identifier?.rawValue else { return }
        if store.remove(id: id) { rebuild() }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let panelController = ShelfPanelController()
    var statusItem: NSStatusItem?
    var globalKeyMonitor: Any?
    var localKeyMonitor: Any?
    var mouseMonitor: Any?
    var shakeLastX: CGFloat = 0
    var shakeLastTime = Date.distantPast
    var shakeReversals = 0

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem?.button?.title = "Shelf"
        let menu = NSMenu()
        menu.addItem(NSMenuItem(title: "Show Shelf", action: #selector(showShelf), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "Clear Shelf", action: #selector(clearShelf), keyEquivalent: ""))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Enable Global Hotkey...", action: #selector(openAccessibility),
                                keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "Quit Shelf", action: #selector(NSApplication.terminate(_:)),
                                keyEquivalent: "q"))
        statusItem?.menu = menu

        localKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.modifierFlags.contains([.command, .shift]) && event.charactersIgnoringModifiers?.lowercased() == "s" {
                self?.panelController.toggle()
                return nil
            }
            return event
        }
        globalKeyMonitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.modifierFlags.contains([.command, .shift]) && event.charactersIgnoringModifiers?.lowercased() == "s" {
                self?.panelController.toggle()
            }
        }
        mouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: .mouseMoved) { [weak self] event in
            self?.recordMouseMovement(event.deltaX)
        }
        NSEvent.addLocalMonitorForEvents(matching: .mouseMoved) { [weak self] event in
            self?.recordMouseMovement(event.deltaX)
            return event
        }
    }

    private func recordMouseMovement(_ x: CGFloat) {
        let now = Date()
        guard abs(x) > 12 else { return }
        if now.timeIntervalSince(shakeLastTime) > 0.6 {
            shakeReversals = 0
        }
        if shakeLastX != 0 && x * shakeLastX < 0 { shakeReversals += 1 }
        shakeLastX = x
        shakeLastTime = now
        if shakeReversals >= 3 {
            shakeReversals = 0
            panelController.show()
        }
    }

    @objc private func showShelf() { panelController.show() }
    @objc private func clearShelf() {
        // Direct access keeps the menu action from changing panel visibility.
        panelController.clear()
    }

    @objc private func openAccessibility() {
        let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!
        NSWorkspace.shared.open(url)
    }
}

func runSelfTest() -> Bool {
    let temp = FileManager.default.temporaryDirectory.appendingPathComponent("Shelf-selftest-\(UUID().uuidString)")
    var store = ItemStore(storageURL: temp)
    let file = ShelfItem(id: "1", kind: .file, value: "/tmp/example.txt", name: "example.txt")
    let duplicate = ShelfItem(id: "2", kind: .file, value: "/tmp/example.txt", name: "copy.txt")
    let url = ShelfItem(id: "3", kind: .url, value: "https://example.com", name: "example.com")
    guard store.add(file), !store.add(duplicate), store.add(url),
          store.items.count == 2,
          store.remove(id: "1"),
          store.items.count == 1,
          store.remove(id: "missing") == false else { return false }
    store.clear()
    guard store.items.isEmpty else { return false }
    try? FileManager.default.removeItem(at: temp)
    return true
}

@main
struct ShelfApp {
    @MainActor
    static func main() {
        if CommandLine.arguments.contains("--selftest") {
            exit(runSelfTest() ? 0 : 1)
        }
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let delegate = AppDelegate()
        app.delegate = delegate
        app.run()
    }
}
