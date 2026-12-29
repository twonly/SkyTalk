import AppKit

/// A small, nonactivating editor that occupies the status item's own rectangle.
/// It only handles keys delivered to its focused field, never global keystrokes.
@MainActor final class MenuReceiver: NSPanel, NSTextFieldDelegate {
    private let field = ReplyField.Field()
    private let accept: (String) -> Void
    private var dismissing = false
    private var expiry: Task<Void, Never>?
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    init(accept: @escaping (String) -> Void) {
        self.accept = accept
        super.init(contentRect: NSRect(x: 0, y: 0, width: 84, height: 24),
                   styleMask: [.nonactivatingPanel, .borderless], backing: .buffered, defer: false)
        title = "声伴回复框"
        isOpaque = false
        isReleasedWhenClosed = false
        isRestorable = false
        hasShadow = false
        appearance = NSAppearance(named: .darkAqua)
        backgroundColor = .clear
        level = .init(rawValue: NSWindow.Level.mainMenu.rawValue + 2)
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        let surface = NSView(frame: NSRect(origin: .zero, size: frame.size))
        surface.wantsLayer = true
        surface.layer?.cornerRadius = 8
        surface.layer?.backgroundColor = NSColor(srgbRed: 0.065, green: 0.12, blue: 0.12, alpha: 1).cgColor
        surface.layer?.borderColor = NSColor(srgbRed: 0.46, green: 0.94, blue: 0.77, alpha: 1).cgColor
        surface.layer?.borderWidth = 1
        contentView = surface
        field.identifier = .init("skydive-menu-reply")
        field.setAccessibilityLabel("声伴回复框")
        field.placeholderAttributedString = NSAttributedString(string: "输入回复",
            attributes: [.foregroundColor: NSColor.white.withAlphaComponent(0.75)])
        field.font = .systemFont(ofSize: 12)
        field.isBordered = false
        field.isBezeled = false
        field.drawsBackground = false
        field.usesSingleLineMode = true
        field.cell?.isScrollable = true
        field.isEditable = true
        field.focusRingType = .none
        field.textColor = .white
        field.delegate = self
        surface.addSubview(field)
    }

    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }

    func begin(at anchor: NSRect) {
        if isVisible && isKeyWindow { makeFirstResponder(field); return }
        field.stringValue = ""
        let rect = NSRect(x: anchor.minX, y: (anchor.midY - 12).rounded(), width: max(60, anchor.width), height: 24)
        setFrame(rect, display: true)
        field.frame = NSRect(x: 6, y: 4, width: rect.width - 12, height: 16)
        makeKeyAndOrderFront(nil)
        guard makeFirstResponder(field), isKeyWindow else { dismiss(); return }
        scheduleDismiss(after: 10)
    }

    private func scheduleDismiss(after seconds: Int) {
        expiry?.cancel()
        expiry = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(seconds)) }
            catch { return }
            self?.dismiss()
        }
    }

    func controlTextDidChange(_ notification: Notification) {
        if isKeyWindow { scheduleDismiss(after: 30) }
    }

    func dismiss() {
        guard !dismissing else { return }
        dismissing = true
        expiry?.cancel()
        expiry = nil
        field.abortEditing()
        field.stringValue = ""
        orderOut(nil)
        dismissing = false
    }

    override func resignKey() {
        super.resignKey()
        if isVisible { dismiss() }
    }

    func controlTextDidBeginEditing(_ obj: Notification) {
        guard let editor = field.currentEditor() as? NSTextView else { return }
        editor.isAutomaticTextReplacementEnabled = false
        editor.isAutomaticSpellingCorrectionEnabled = false
        editor.isAutomaticQuoteSubstitutionEnabled = false
        editor.isAutomaticTextCompletionEnabled = false
        editor.allowsUndo = false
    }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy command: Selector) -> Bool {
        if command == #selector(NSResponder.insertNewline(_:)) {
            guard !textView.hasMarkedText() else { return false }
            guard isVisible, isKeyWindow, field.currentEditor() === textView else { dismiss(); return true }
            let text = textView.string
            dismiss()
            if !text.isEmpty { accept(text) }
            return true
        }
        if command == #selector(NSResponder.cancelOperation(_:)) { dismiss(); return true }
        return false
    }
}
