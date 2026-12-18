import Cocoa

struct TypingStep {
    let character: Character
    let delayMS: Int
    let pause: Int
}

func typingPlan(_ text: String) -> [TypingStep] {
    let words = text.split(whereSeparator: { $0.isWhitespace || $0.isNewline })
    var result = [TypingStep]()
    var nextBreak = Int.random(in: 5...12)
    for (index, word) in words.enumerated() {
        if index > 0 {
            let takeBreak = index == nextBreak
            if takeBreak { nextBreak += Int.random(in: 5...12) }
            result.append(TypingStep(character:" ",delayMS:100,pause:takeBreak ? Int.random(in:5...45) : 0))
        }
        for character in word where !character.unicodeScalars.contains(where: { $0.properties.generalCategory == .control }) {
            result.append(TypingStep(character:character,delayMS:Int.random(in:55...155),pause:0))
        }
    }
    return result
}

private func attribute(_ element:AXUIElement, _ name:String) -> CFTypeRef? {
    var value: CFTypeRef?
    guard AXUIElementCopyAttributeValue(element,name as CFString,&value) == .success else { return nil }
    return value
}

private func focusedField() -> AXUIElement? {
    guard let field = attribute(AXUIElementCreateSystemWide(),kAXFocusedUIElementAttribute),
          CFGetTypeID(field) == AXUIElementGetTypeID() else { return nil }
    return (field as! AXUIElement)
}

private func selection(_ field:AXUIElement) -> CFRange? {
    guard let value = attribute(field,kAXSelectedTextRangeAttribute),
          CFGetTypeID(value) == AXValueGetTypeID() else { return nil }
    var range = CFRange()
    guard AXValueGetValue(value as! AXValue,.cfRange,&range) else { return nil }
    return range
}

private func caret(_ field:AXUIElement) -> Int? {
    guard let range = selection(field), range.length == 0 else { return nil }
    return range.location
}

@MainActor
struct Destination {
    let field: AXUIElement
    let pid: pid_t
    var offset: Int
    init() throws {
        var editable: DarwinBoolean = false
        var owner: pid_t = 0
        guard let target = focusedField(),
              AXUIElementGetPid(target,&owner) == .success,
              let role = attribute(target,kAXRoleAttribute) as? String,
              [kAXTextAreaRole,kAXTextFieldRole,kAXComboBoxRole].contains(role),
              attribute(target,kAXSubroleAttribute) as? String != kAXSecureTextFieldSubrole,
              AXUIElementIsAttributeSettable(target,kAXSelectedTextAttribute as CFString,&editable) == .success,
              editable.boolValue, let position = caret(target) else {
            throw Issue("Click inside a supported editable text field with no text selected, then press Shift + F5.")
        }
        field = target
        pid = owner
        offset = position
    }
    func check() throws {
        try Task.checkCancellation()
        guard NSWorkspace.shared.frontmostApplication?.processIdentifier == pid,
              let current = focusedField(), CFEqual(current,field), caret(field) == offset else {
            throw Issue("Typing stopped because the field or insertion point changed.")
        }
    }
    mutating func insert(_ character:Character) throws {
        try check()
        let text = String(character)
        guard AXUIElementSetAttributeValue(field,kAXSelectedTextAttribute as CFString,text as CFString) == .success else {
            throw Issue("This field rejected typing. Check the partial answer.")
        }
        // TextEdit can leave the replacement selected instead of advancing the caret.
        if let range = selection(field), range.length > 0 {
            var end = CFRange(location:offset + text.utf16.count,length:0)
            guard range.location == offset, range.length == text.utf16.count,
                  attribute(field,kAXSelectedTextAttribute) as? String == text,
                  let current = focusedField(), CFEqual(field,current),
                  let value = AXValueCreate(.cfRange,&end),
                  AXUIElementSetAttributeValue(field,kAXSelectedTextRangeAttribute as CFString,value) == .success else {
                throw Issue("Typing stopped because the text selection changed.")
            }
        }
        offset += text.utf16.count
    }
}

extension App {
    @objc func typeAnswer() {
        guard !connecting else { openWindow(); return }
        if job != nil { stop(); return }
        let steps = typingPlan(response)
        guard !steps.isEmpty else { show("Press F5 to get an answer first."); return }
        guard AXIsProcessTrusted() else {
            show("Enable Pointwise in Privacy & Security → Accessibility, then retry Shift + F5.")
            accessibilitySettings()
            return
        }
        let fromWindow = window?.isKeyWindow == true
        let idle = item.button?.title
        job = Task {
            defer { item.button?.title = idle ?? " F5"; job = nil }
            do {
                if fromWindow { try await countdown(5,message:"Click the destination field") }
                else { try await Task.sleep(nanoseconds:250_000_000) }
                guard !NSApp.isActive else { throw Issue("Focus a field in another app to type.") }
                var destination = try Destination()
                panel?.orderOut(nil)
                item.button?.title = " Typing"
                for (index,step) in steps.enumerated() {
                    for second in (0..<step.pause).reversed() {
                        try destination.check()
                        status = "Paused · \(second+1)s remaining"
                        item.button?.title = " \(second+1)s"
                        try await Task.sleep(nanoseconds:1_000_000_000)
                    }
                    if step.pause > 0 { item.button?.title = " Typing" }
                    try destination.insert(step.character)
                    status = "Typing · \(index+1) of \(steps.count)"
                    try await Task.sleep(nanoseconds:UInt64(step.delayMS)*1_000_000)
                }
                try destination.check()
                show("Finished typing. Review your answer.")
            } catch { if !Task.isCancelled { show(error.localizedDescription) } }
        }
    }
}
