import QtQuick
import Quickshell.Io
import qs.Common
import qs.Services
import qs.Modules.Plugins

PluginComponent {
    id: root

    property string sourceContent: ""
    property string fileExtension: ""
    property bool previewActive: false
    property string lastRenderedContent: ""
    // The render key covers style and line numbers too, so a settings change
    // re-renders even when the content is unchanged, and a render that was
    // already running cannot dedupe away a later settings change.
    property string lastRenderedStyle: ""
    property bool lastRenderedLineNumbers: false
    property bool renderRunning: false
    property bool renderPending: false
    // The module toggle takes precedence once set; when it has never been
    // touched, fall back to the core Notepad line-numbers setting, which the
    // preview followed before this module added its own toggle.
    property bool showLineNumbers: pluginData.showLineNumbers ?? SettingsData.notepadShowLineNumbers
    property string style: pluginData.style || "github-dark"

    Component.onCompleted: {
        refreshSettings()
    }

    Connections {
        target: SettingsData
        function onBuiltInPluginSettingsChanged() {
            refreshSettings()
        }
        function onNotepadShowLineNumbersChanged() {
            if (previewActive)
                renderDebounce.restart()
        }
    }

    onPluginDataChanged: {
        if (previewActive)
            renderDebounce.restart()
    }

    Timer {
        id: renderDebounce
        interval: 350
        repeat: false
        onTriggered: renderHighlightedHtml()
    }

    function refreshSettings() {
        sourceContent = SettingsData.getBuiltInPluginSetting("dankNotepadModule", "sourceContent", "")
        fileExtension = SettingsData.getBuiltInPluginSetting("dankNotepadModule", "currentFileExtension", "")
        previewActive = SettingsData.getBuiltInPluginSetting("dankNotepadModule", "previewActive", false)

        if (previewActive) {
            renderDebounce.restart()
        }
    }

    function getChromaLanguage() {
        const ext = (fileExtension || "").toLowerCase()
        switch (ext) {
        case "go":
            return "go"
        case "js":
        case "jsx":
        case "mjs":
            return "javascript"
        case "ts":
        case "tsx":
            return "typescript"
        case "py":
            return "python"
        case "rs":
            return "rust"
        case "c":
            return "c"
        case "cpp":
        case "cc":
        case "hpp":
            return "cpp"
        case "java":
            return "java"
        case "kt":
            return "kotlin"
        case "lua":
            return "lua"
        case "sql":
            return "sql"
        case "yaml":
        case "yml":
            return "yaml"
        case "toml":
            return "toml"
        case "ini":
        case "cfg":
        case "conf":
            return "ini"
        case "json":
            return "json"
        case "html":
        case "htm":
        case "xhtml":
            return "html"
        case "xml":
            return "xml"
        case "css":
            return "css"
        case "sh":
        case "bash":
        case "zsh":
            return "bash"
        case "md":
        case "markdown":
        case "mdown":
            return "markdown"
        default:
            return detectLanguageFromContent()
        }
    }

    // Notes saved as .txt (or without an extension) get their language
    // guessed from the content so chroma can still color the tokens.
    function detectLanguageFromContent() {
        const text = sourceContent
        if (text.trim().length === 0)
            return ""

        const head = text.slice(0, 500)
        if (/<!doctype html|<html[\s>]/i.test(head))
            return "html"
        if (/^\s*```/.test(text))
            return "markdown"
        if (/^\s*[{[]/.test(head) && /"[a-z0-9_]+":/i.test(head))
            return "json"
        if (/^#!.*\b(bash|zsh|sh)\b/m.test(head))
            return "bash"
        if (/^(?:from|import)\s+[a-z_]+|def\s+[a-z_]+\s*\(/im.test(head))
            return "python"
        if (/=>|function\s*\(|const\s+[a-z_$]+\s*=/i.test(head))
            return "javascript"
        return ""
    }

    // UTF-8 byte length of a string: JS strings count UTF-16 units, but the
    // kernel counts bytes when it enforces the per-argument size limit.
    function utf8ByteLength(text) {
        let bytes = 0
        for (let i = 0; i < text.length; ++i) {
            const code = text.charCodeAt(i)
            if (code < 0x80)
                bytes += 1
            else if (code < 0x800)
                bytes += 2
            else if (code >= 0xD800 && code <= 0xDBFF && i + 1 < text.length) {
                bytes += 4  // surrogate pair: one astral code point
                ++i
            } else
                bytes += 3
        }
        return bytes
    }

    function renderHighlightedHtml() {
        if (!previewActive)
            return

        if (!sourceContent || sourceContent.trim().length === 0) {
            SettingsData.setBuiltInPluginSetting("dankNotepadModule", "highlightedHtml", "")
            lastRenderedContent = ""
            lastRenderedStyle = ""
            lastRenderedLineNumbers = false
            return
        }

        if (sourceContent === lastRenderedContent && style === lastRenderedStyle
                && showLineNumbers === lastRenderedLineNumbers && !renderPending)
            return

        // The content is passed as a process argument, which the kernel limits
        // to 128 KiB per argument (MAX_ARG_STRLEN). Count UTF-8 bytes, not
        // characters: a non-ASCII note can pass a character guard and still
        // exceed it, and a failed start never fires onExited, which would
        // wedge renderRunning. Fall back to plain escaped text for huge notes.
        if (utf8ByteLength(sourceContent) > 120000) {
            const escaped = sourceContent.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;")
            SettingsData.setBuiltInPluginSetting("dankNotepadModule", "highlightedHtml", "<pre>" + escaped + "</pre>")
            lastRenderedContent = sourceContent
            lastRenderedStyle = style
            lastRenderedLineNumbers = showLineNumbers
            return
        }

        if (renderRunning) {
            renderPending = true
            return
        }

        const lang = getChromaLanguage()
        const isMarkdown = lang === "markdown"

        chromaProcess.renderContent = sourceContent
        chromaProcess.mode = isMarkdown ? "markdown" : "code"
        chromaProcess.language = isMarkdown ? "" : lang
        chromaProcess.styleName = style
        chromaProcess.showLineNumbers = showLineNumbers

        renderRunning = true
        chromaProcess.running = true
    }

    Process {
        id: chromaProcess

        property string renderContent: ""
        property string mode: "code"
        property string language: ""
        property string styleName: "github-dark"
        property bool showLineNumbers: false

        // Note content is passed as positional sh arguments ($1..$5) rather than
        // through Process.environment, which this Quickshell build cannot convert.
        command: ["sh", "-c", "CONTENT=$1; MODE=$2; LANG=$3; STYLE=$4; LINE_NUMBERS_FLAG=$5; if [ \"$MODE\" = \"markdown\" ]; then printf '%s' \"$CONTENT\" | dms chroma --markdown --inline --style \"$STYLE\" $LINE_NUMBERS_FLAG; elif [ -n \"$LANG\" ]; then printf '%s' \"$CONTENT\" | dms chroma --inline --style \"$STYLE\" -l \"$LANG\" $LINE_NUMBERS_FLAG; else printf '%s' \"$CONTENT\" | dms chroma --inline --style \"$STYLE\" $LINE_NUMBERS_FLAG; fi", "sh", renderContent, mode, language, styleName, showLineNumbers ? "--line-numbers" : ""]

        stdout: StdioCollector {
            onStreamFinished: {
                let html = text
                // Ensure code blocks wrap instead of overflowing
                html = html.replace(/<pre([^>]*)>/g, function(match, attrs) {
                    if (attrs && attrs.indexOf("style=") !== -1) {
                        return '<pre' + attrs.replace(/style=\"([^\"]*)\"/, 'style="white-space:pre-wrap;word-break:break-word;$1"') + '>'
                    }
                    return '<pre style="white-space:pre-wrap;word-break:break-word;"' + (attrs || "") + '>'
                })
                // Record the attempt even when it failed: clearing highlightedHtml
                // re-enters refreshSettings(), which would otherwise retry forever.
                root.lastRenderedContent = chromaProcess.renderContent
                root.lastRenderedStyle = chromaProcess.styleName
                root.lastRenderedLineNumbers = chromaProcess.showLineNumbers
                if (html.trim().length > 0) {
                    SettingsData.setBuiltInPluginSetting("dankNotepadModule", "highlightedHtml", html)
                }
            }
        }

        stderr: StdioCollector {
            onStreamFinished: {
                if (text.trim()) {
                    console.warn("DankNotepadModule: chroma error", text.trim())
                    SettingsData.setBuiltInPluginSetting("dankNotepadModule", "highlightedHtml", "")
                }
            }
        }

        onExited: {
            renderRunning = false
            if (renderPending) {
                renderPending = false
                Qt.callLater(renderHighlightedHtml)
            }
        }
    }
}
