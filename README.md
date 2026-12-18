# Pointwise

Pointwise is a free Mac app that answers a question visible on your screen. Review the response in an editable window, copy it, or point to an available answer choice. Use it only where screen capture and AI assistance are permitted.

[Website](https://microwave32.github.io/Pointwise/) · [Download Pointwise 1.4 for Mac](https://github.com/microwave32/Pointwise/releases/download/v1.4/Pointwise-1.4-Community-Universal.dmg) · [SHA-256 checksum](https://github.com/microwave32/Pointwise/releases/download/v1.4/Pointwise-1.4-Community-Universal.dmg.sha256)

## Installation

Open the DMG and drag Pointwise into Applications. This community release was tested on Intel. The Apple silicon binary was cross-compiled and verified, but has not been tested on Apple silicon hardware.

Pointwise supports Apple silicon and Intel Macs running macOS 14 or later. The Community DMG contains both architectures. It is ad hoc signed and unnotarized. macOS may block it. Only install software you trust. You can also review the source and compile a native copy using the instructions below.

Open Pointwise.app and choose a connection. Quit any other version first to avoid shortcut conflicts. The community build has separate permissions. Reopen it from the Dock or the F5 menu bar item.

## Getting started

Click Capture screen to hide the window and start a three-second countdown. For multiple choice, the window stays out of the way when the pointer moves. Open Pointwise to review the answer. A successful new request replaces the current draft. Copy any text you want to keep first.

Edit the answer or enter your own text. Click Type answer and focus the destination in another app within five seconds. The window shows typing progress, pauses and a Stop button. Global shortcuts from other apps skip the initial countdown.

1. Choose ChatGPT to use the locally installed [Codex CLI](https://developers.openai.com/codex/auth) and its browser sign-in. Codex usage limits apply. Alternatively, choose API key and enter your own [OpenAI API key](https://platform.openai.com/api-keys) in the masked field. API usage is billed separately. Pointwise saves the key in macOS Keychain and uses it directly with the OpenAI Responses API on first capture. Never paste a key into chat. Account lets you replace or remove the key and change modes. Disconnecting leaves the shared Codex session intact. Removing the local key does not revoke it on the OpenAI platform.
2. Use the Screen Recording button to enable Pointwise in System Settings → Privacy & Security → Screen Recording (or Screen & System Audio Recording). Quit and reopen if prompted.
3. Show one question and any choices. Hide sensitive content on that display. Press F5 (Fn + F5 if the top row controls system features). If F5 is unavailable, use the menu command.
4. Keep the page still while the menu shows … . Press F5 again to cancel movement. Cancellation cannot recall a request already sent. Read the answer in the popup or hover over the first menu item for the full result. Verify it before clicking.

## Privacy and permissions

Each request sends the full display under the pointer to OpenAI through the selected provider. API mode sends the image from memory with storage disabled in the request. In Codex mode, Pointwise runs an ephemeral read-only session and temporarily stores a JPEG, CLI output and answer in a private temporary folder and removes it when the request finishes. A crash or forced quit may leave temporary files. A second local capture checks for changes near the target. This check can miss changes. F5 moves the cursor without clicking. Hover effects may occur. Predictions and coordinates can be wrong.

## Typing a response

Press F5 to answer a visible question. Review the result, click inside the destination with no text selected, then press Shift + F5 (add Fn where needed). On first use, allow Pointwise under Privacy & Security → Accessibility. Add Pointwise.app using + if missing. Return to the field and retry. The menu also has a Type answer command.

Pointwise inserts the last answer one character at a time using macOS Accessibility. It waits 55–155 ms between letters and takes a random 5–45 second break after every 5–12 words if more words remain. The menu bar counts down each break. Short answers may finish without a break. Line breaks and tabs become spaces. It never presses Return or clicks Submit.

Press F5 or Shift + F5 during typing to stop, including during a break. Changing the focused field or moving the caret stops insertion. Already inserted text remains. Starting again types the entire answer from the beginning. Password fields and editors without writable Accessibility selected text are unsupported. Use a plain text editor if your destination rejects insertion.

## Build

Quit before rebuilding. Run ./build.sh --preview for the separate preview or ./build.sh to replace Pointwise.app with Xcode Command Line Tools installed (Swift 6.1 or compatible). This builds a locally signed app for the host CPU and runs offline tests. Run ./package.sh --community to build a universal DMG with both arm64 and x86_64 executables. macOS may ask again for permissions after rebuilding. Local builds are not notarized.

`Pointwise.app/Contents/MacOS/Pointwise --live-test` sends a synthetic math question to Codex and verifies the answer and coordinates without capturing the desktop or moving the mouse.
