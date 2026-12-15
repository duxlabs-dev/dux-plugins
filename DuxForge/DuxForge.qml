import QtQuick
import Quickshell.Io
import qs.Common
import qs.DCommon.Common
import qs.DCommon.Widgets
import qs.Modules.Plugins
import qs.Services
import "DuxForge.js" as Forge

EditorPluginComponent {
    id: root

    readonly property string filePath: editor?.filePath ?? ""
    readonly property var target: Forge.detect(filePath)
    // The config the shown results belong to; it stays after switching to an unrelated tab.
    property var checked: null
    // idle, running, ok, problems or missing
    property string status: "idle"
    property var problems: []
    property string general: ""
    property bool generated: false
    property var fileColors: []
    property bool validateOnSave: true
    property bool showPanelOnProblems: true

    readonly property int maxColors: 64
    // Past this many UTF-16 units the color scan is skipped: config files are far smaller.
    readonly property int maxScanLength: 2000000
    readonly property var themeColors: [Style.primary, Style.secondary, Style.tertiary, Style.error, Style.primaryContainer, Style.secondaryContainer, Style.tertiaryContainer, Style.surface, Style.surfaceVariant, Style.onSurface, Style.outline]

    property bool _exited: false
    property bool _fromSave: false
    property var _pending: null

    commands: [
        {
            "id": "checkConfig",
            "title": I18n.tr("Check Config", "Dux Forge command that validates the compositor config"),
            "icon": "fact_check",
            "shortcut": "Ctrl+Alt+V",
            "run": () => root.checkCurrent()
        },
        {
            "id": "pickColor",
            "title": I18n.tr("Pick Color from Screen", "Dux Forge command"),
            "icon": "colorize",
            "shortcut": "Ctrl+Alt+C",
            "run": () => root.pickColor()
        }
    ]

    function loadSettings() {
        validateOnSave = pluginService?.loadPluginData(pluginId, "validateOnSave", true) ?? true;
        showPanelOnProblems = pluginService?.loadPluginData(pluginId, "showPanelOnProblems", true) ?? true;
    }

    function checkCurrent() {
        if (!target && !checked) {
            ToastService.showInfo(I18n.tr("Open a niri, Hyprland or Mango config to check it.", "Dux Forge toast"));
            return;
        }
        validate(target ?? checked, false);
    }

    function validate(config, fromSave) {
        if (validator.running) {
            _pending = {
                "config": config,
                "fromSave": fromSave
            };
            return;
        }
        checked = config;
        status = "running";
        _exited = false;
        _fromSave = fromSave;
        validator.environment = Forge.environment(config);
        validator.command = Forge.command(config);
        validator.running = true;
    }

    function finish(exitCode, output) {
        const result = Forge.parse(checked.kind, output, checked.dir);
        // Mango runs through sh, which reports a missing command as 127.
        if (exitCode === 127 && result.problems.length === 0) {
            status = "missing";
            problems = [];
            general = "";
            return;
        }
        problems = result.problems;
        general = result.general || (exitCode !== 0 && result.problems.length === 0 ? I18n.tr("The check failed with exit code %1.", "Dux Forge status").arg(exitCode) : "");
        status = problems.length > 0 || general ? "problems" : "ok";
        if (status !== "problems" || !_fromSave)
            return;
        if (showPanelOnProblems)
            showSidePanel();
        else
            ToastService.showWarning(I18n.tr("%1 found problems in its config.", "Dux Forge toast, %1 is niri, Hyprland or Mango").arg(checked.name));
    }

    // Copies the document, so it runs on tab switches, saves and panel opens, never per keystroke.
    function scanDocument() {
        if (!sidePanelShown && !target) {
            generated = false;
            fileColors = [];
            return;
        }
        const text = editor?.getText() ?? "";
        generated = !!target && Forge.isGenerated(text);
        fileColors = sidePanelShown && text.length <= maxScanLength ? Forge.findColors(text, maxColors, target?.kind === "mango") : [];
    }

    function pickColor() {
        if (!picker.running)
            picker.running = true;
    }

    function shortPath(file) {
        const dir = checked?.dir ?? "";
        return dir && file.startsWith(dir + "/") ? file.slice(dir.length + 1) : file;
    }

    function hex(color) {
        return "#" + color.toString().slice(-6);
    }

    function followTarget() {
        if (target && target.id !== checked?.id)
            validate(target, false);
    }

    onTargetChanged: followTarget()
    onSidePanelShownChanged: {
        if (sidePanelShown)
            scanDocument();
    }

    Component.onCompleted: {
        loadSettings();
        scanDocument();
        followTarget();
    }

    property Connections _editorEvents: Connections {
        target: root.editor

        function onActiveDocumentChanged() {
            root.scanDocument();
        }

        function onDocumentSaved(path) {
            const config = Forge.detect(path);
            if (config && root.validateOnSave)
                root.validate(config, true);
            if (path === root.filePath)
                root.scanDocument();
        }

        function onDocumentLoaded(path) {
            if (path === root.filePath)
                root.scanDocument();
        }
    }

    property Connections _settingsEvents: Connections {
        target: root.pluginService

        function onPluginDataChanged(id) {
            if (id === root.pluginId)
                root.loadSettings();
        }
    }

    property Process _validator: Process {
        id: validator

        stdout: StdioCollector {
            id: validatorOut
        }
        stderr: StdioCollector {
            id: validatorErr
        }
        onExited: exitCode => {
            root._exited = true;
            root.finish(exitCode, validatorOut.text + "\n" + validatorErr.text);
        }
        // A binary that cannot start reports no exit.
        onRunningChanged: {
            if (running)
                return;
            if (!root._exited) {
                root.status = "missing";
                root.problems = [];
                root.general = "";
            }
            if (!root._pending)
                return;
            const next = root._pending;
            root._pending = null;
            root.validate(next.config, next.fromSave);
        }
    }

    property bool _pickerExited: false
    property Process _picker: Process {
        id: picker

        command: ["dms", "color", "pick", "--hex", "--raw"]
        stdout: StdioCollector {
            id: pickerOut
        }
        onRunningChanged: {
            if (running) {
                root._pickerExited = false;
                return;
            }
            if (!root._pickerExited)
                ToastService.showError(I18n.tr("Picking a color needs the dms command.", "Dux Forge toast"));
        }
        onExited: exitCode => {
            root._pickerExited = true;
            const picked = pickerOut.text.trim();
            if (exitCode !== 0 || !/^#[0-9a-fA-F]{6}$/.test(picked))
                return;
            root.editor?.insertText(Forge.formatColor(root.target?.kind ?? "", picked));
        }
    }

    statusItem: Component {
        Item {
            id: chip

            readonly property bool shown: root.target !== null && root.checked?.id === root.target.id
            readonly property string label: {
                switch (root.status) {
                case "running":
                    return I18n.tr("Checking...", "Dux Forge status bar item");
                case "ok":
                    return root.checked.name;
                case "missing":
                    return I18n.tr("%1 not found", "Dux Forge status bar item, %1 is niri, Hyprland or Mango").arg(root.checked.name);
                case "problems":
                    return root.problems.length <= 1 ? I18n.tr("1 problem", "Dux Forge status bar item") : I18n.tr("%1 problems", "Dux Forge status bar item").arg(root.problems.length);
                }
                return "";
            }

            visible: shown
            implicitWidth: shown ? chipRow.implicitWidth + Style.spacingS * 2 : 0
            implicitHeight: chipRow.implicitHeight

            Row {
                id: chipRow

                anchors.centerIn: parent
                spacing: Style.spacingXS

                DIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: root.status === "ok" ? "check_circle" : root.status === "running" ? "pending" : "error"
                    size: Style.iconSizeSmall
                    color: root.status === "ok" ? Style.primary : root.status === "running" ? Style.onSurfaceVariant : Style.error
                }

                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: chip.label
                    color: Style.surfaceVariantText
                    font.pixelSize: Style.fontSizeSmall
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.toggleSidePanel()
            }
        }
    }

    sidePanel: Component {
        DFlickable {
            id: panel

            contentHeight: panelColumn.implicitHeight + Style.spacingM * 2
            clip: true

            Column {
                id: panelColumn

                x: Style.spacingM
                y: Style.spacingM
                width: panel.width - Style.spacingM * 2
                spacing: Style.spacingM

                StyledText {
                    width: parent.width
                    text: {
                        if (root.checked === null)
                            return I18n.tr("Open a niri, Hyprland or Mango config. It is checked when you open it and every time you save.", "Dux Forge panel hint");
                        if (root.target === null)
                            return I18n.tr("This file is not part of a config. Showing the last %1 config checked.", "Dux Forge panel hint, %1 is niri, Hyprland or Mango").arg(root.checked.name);
                        if (root.validateOnSave)
                            return I18n.tr("%1 checks this config each time you save. Select a problem to go to it.", "Dux Forge panel hint, %1 is niri, Hyprland or Mango").arg(root.checked.name);
                        return I18n.tr("Check this config with the refresh button. Select a problem to go to it.", "Dux Forge panel hint");
                    }
                    color: Style.surfaceVariantText
                    font.pixelSize: Style.fontSizeSmall
                    wrapMode: Text.WordWrap
                    horizontalAlignment: Text.AlignLeft
                }

                Notice {
                    visible: root.generated
                    icon: "warning"
                    text: I18n.tr("DMS writes this file. Your changes are replaced the next time the theme or settings change.", "Dux Forge panel warning on a generated file")
                }

                SectionLabel {
                    text: I18n.tr("Config", "Dux Forge panel section")
                }

                Item {
                    width: parent.width
                    height: Math.max(statusText.implicitHeight, recheck.height)
                    visible: root.checked !== null

                    DIcon {
                        id: statusIcon

                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        name: root.status === "ok" ? "check_circle" : root.status === "running" ? "pending" : "error"
                        size: Style.iconSize
                        color: root.status === "ok" ? Style.primary : root.status === "running" ? Style.onSurfaceVariant : Style.error
                    }

                    StyledText {
                        id: statusText

                        anchors.left: statusIcon.right
                        anchors.right: recheck.left
                        anchors.leftMargin: Style.spacingS
                        anchors.rightMargin: Style.spacingS
                        anchors.verticalCenter: parent.verticalCenter
                        text: {
                            const name = root.checked?.name ?? "";
                            switch (root.status) {
                            case "running":
                                return I18n.tr("Checking the %1 config…", "Dux Forge panel status, %1 is niri, Hyprland or Mango").arg(name);
                            case "ok":
                                return I18n.tr("The %1 config is valid", "Dux Forge panel status, %1 is niri, Hyprland or Mango").arg(name);
                            case "missing":
                                return I18n.tr("%1 is not installed, so the config cannot be checked", "Dux Forge panel status, %1 is niri, Hyprland or Mango").arg(name);
                            case "problems":
                                return I18n.tr("%1 rejects this config", "Dux Forge panel status, %1 is niri, Hyprland or Mango").arg(name);
                            }
                            return "";
                        }
                        color: Style.onSurface
                        font.pixelSize: Style.fontSizeMedium
                        wrapMode: Text.WordWrap
                        horizontalAlignment: Text.AlignLeft
                    }

                    DIconButton {
                        id: recheck

                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        iconName: "refresh"
                        enabled: root.status !== "running"
                        tooltipText: I18n.tr("Check Config", "Dux Forge command that validates the compositor config")
                        onClicked: root.checkCurrent()
                    }
                }

                Notice {
                    visible: root.status === "problems" && root.general !== ""
                    icon: "error"
                    text: root.general
                }

                Column {
                    width: parent.width
                    spacing: Style.groupedListGap
                    visible: root.status === "problems" && root.problems.length > 0

                    Repeater {
                        model: root.status === "problems" ? root.problems : []

                        DListItem {
                            id: problem

                            required property var modelData
                            required property int index

                            width: parent.width
                            implicitHeight: problemColumn.implicitHeight + Style.spacingS * 2
                            firstInGroup: index === 0
                            lastInGroup: index === root.problems.length - 1
                            surfaceColor: Style.chipSurface
                            Accessible.name: modelData.message
                            onClicked: root.editor?.openFile(modelData.file, modelData.line)

                            Column {
                                id: problemColumn

                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.leftMargin: Style.spacingM
                                anchors.rightMargin: Style.spacingM
                                spacing: Style.spacingXXS

                                StyledText {
                                    width: parent.width
                                    text: problem.modelData.found ? I18n.tr("Unknown value %1", "Dux Forge problem, %1 is the text from the config").arg("`" + problem.modelData.found + "`") : problem.modelData.message
                                    color: problem.contentColor
                                    font.pixelSize: Style.fontSizeSmall
                                    wrapMode: Text.WordWrap
                                    maximumLineCount: 3
                                    elide: Text.ElideRight
                                    horizontalAlignment: Text.AlignLeft
                                }

                                StyledText {
                                    width: parent.width
                                    text: I18n.tr("%1, line %2", "Dux Forge problem location").arg(root.shortPath(problem.modelData.file)).arg(problem.modelData.line)
                                    color: problem.supportingContentColor
                                    font.pixelSize: Style.fontSizeSmall
                                    elide: Text.ElideMiddle
                                    horizontalAlignment: Text.AlignLeft
                                }

                                StyledText {
                                    width: parent.width
                                    visible: text !== ""
                                    text: problem.modelData.also.length === 0 ? "" : I18n.tr("Same keys as %1", "Dux Forge key binding conflict, %1 lists the other bindings").arg(problem.modelData.also.map(o => I18n.tr("%1, line %2", "Dux Forge problem location").arg(root.shortPath(o.file)).arg(o.line)).join("; "))
                                    color: problem.supportingContentColor
                                    font.pixelSize: Style.fontSizeSmall
                                    wrapMode: Text.WordWrap
                                    maximumLineCount: 2
                                    elide: Text.ElideRight
                                    horizontalAlignment: Text.AlignLeft
                                }

                                StyledText {
                                    width: parent.width
                                    visible: text !== ""
                                    text: problem.modelData.detail
                                    color: problem.supportingContentColor
                                    font.pixelSize: Style.fontSizeSmall
                                    wrapMode: Text.WordWrap
                                    maximumLineCount: 2
                                    elide: Text.ElideRight
                                    horizontalAlignment: Text.AlignLeft
                                }
                            }
                        }
                    }
                }

                SectionLabel {
                    text: I18n.tr("Colors in This File", "Dux Forge panel section")
                }

                StyledText {
                    width: parent.width
                    visible: root.fileColors.length === 0
                    text: I18n.tr("No colors found", "Dux Forge panel hint")
                    color: Style.surfaceVariantText
                    font.pixelSize: Style.fontSizeSmall
                }

                Flow {
                    width: parent.width
                    spacing: Style.spacingXS
                    visible: root.fileColors.length > 0

                    Repeater {
                        model: root.fileColors

                        DColorButton {
                            required property var modelData

                            swatchColor: modelData.color
                            enabled: root.filePath !== ""
                            tooltipText: I18n.tr("%1, line %2", "Dux Forge color tooltip, %1 is the color as written").arg(modelData.key).arg(modelData.line)
                            onClicked: root.editor?.openFile(root.filePath, modelData.line)
                        }
                    }
                }

                SectionLabel {
                    text: I18n.tr("Theme Colors", "Dux Forge panel section")
                }

                Flow {
                    width: parent.width
                    spacing: Style.spacingXS

                    Repeater {
                        model: root.themeColors

                        DColorButton {
                            required property color modelData

                            swatchColor: modelData
                            tooltipText: I18n.tr("Insert %1", "Dux Forge theme color tooltip, %1 is a hex color").arg(root.hex(modelData))
                            onClicked: root.editor?.insertText(Forge.formatColor(root.target?.kind ?? "", root.hex(modelData)))
                        }
                    }
                }

                DButton {
                    variant: "tonal"
                    iconName: "colorize"
                    text: I18n.tr("Pick from Screen", "Dux Forge panel button")
                    busy: picker.running
                    onClicked: root.pickColor()
                }
            }
        }
    }

    component SectionLabel: StyledText {
        width: parent ? parent.width : 0
        color: Style.primary
        font.pixelSize: Style.fontSizeSmall
        font.weight: Style.fontWeightMedium
        horizontalAlignment: Text.AlignLeft
    }

    component Notice: Rectangle {
        id: notice

        property string icon: ""
        property alias text: noticeText.text

        width: parent ? parent.width : 0
        implicitHeight: noticeText.implicitHeight + Style.spacingS * 2
        radius: Style.cornerRadiusM
        color: Style.errorContainer

        DIcon {
            id: noticeIcon

            anchors.left: parent.left
            anchors.leftMargin: Style.spacingS
            anchors.top: parent.top
            anchors.topMargin: Style.spacingS
            name: notice.icon
            size: Style.iconSizeSmall
            color: Style.onErrorContainer
        }

        StyledText {
            id: noticeText

            anchors.left: noticeIcon.right
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.leftMargin: Style.spacingS
            anchors.rightMargin: Style.spacingS
            anchors.topMargin: Style.spacingS
            color: Style.onErrorContainer
            font.pixelSize: Style.fontSizeSmall
            wrapMode: Text.WordWrap
            horizontalAlignment: Text.AlignLeft
        }
    }
}
