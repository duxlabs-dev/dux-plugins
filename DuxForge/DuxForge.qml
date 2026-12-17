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
    // Stays on the last config checked when a file outside any config is shown.
    property var checked: null
    // idle, running, ok, problems or missing
    property string status: "idle"
    property var problems: []
    property string general: ""
    property bool generated: false
    property var fileColors: []
    property bool validateOnSave: true
    property bool showPanelOnProblems: true
    property string editingColor: ""
    property bool dmsColorsAvailable: false
    property bool dmsColorsIncluded: false
    property bool _mainToml: false
    readonly property string checkedId: checked?.id ?? ""
    readonly property string mainPath: sidePanelShown && checked ? Forge.mainFile(checked, _mainToml) : ""

    readonly property int maxColors: 64
    readonly property int maxScanLength: 2000000
    readonly property var themeColors: [
        {
            "name": I18n.tr("Primary", "theme color role"),
            "color": Style.primary
        },
        {
            "name": I18n.tr("Secondary", "theme color role"),
            "color": Style.secondary
        },
        {
            "name": I18n.tr("Tertiary", "theme color role"),
            "color": Style.tertiary
        },
        {
            "name": I18n.tr("Error", "theme color role"),
            "color": Style.error
        },
        {
            "name": I18n.tr("Primary Container", "theme color role"),
            "color": Style.primaryContainer
        },
        {
            "name": I18n.tr("Secondary Container", "theme color role"),
            "color": Style.secondaryContainer
        },
        {
            "name": I18n.tr("Tertiary Container", "theme color role"),
            "color": Style.tertiaryContainer
        },
        {
            "name": I18n.tr("Surface", "theme color role"),
            "color": Style.surface
        },
        {
            "name": I18n.tr("Surface Variant", "theme color role"),
            "color": Style.surfaceVariant
        },
        {
            "name": I18n.tr("On Surface", "theme color role"),
            "color": Style.onSurface
        },
        {
            "name": I18n.tr("Outline", "theme color role"),
            "color": Style.outline
        }
    ]

    property bool _exited: false
    property var _job: null
    property var _pending: null
    // Last result per config id, so tab switches never re-run a check.
    property var _results: ({})
    // {file, make}: an edit waiting for its file to open; make(text) returns the edit or null.
    property var _pendingEdit: null

    signal screenColorPicked(string hex)

    commands: [
        {
            "id": "checkConfig",
            "title": I18n.tr("Check Config", "Dux Forge command that validates the compositor config"),
            "icon": "fact_check",
            "shortcut": "Ctrl+Alt+V",
            "menu": false,
            "run": () => root.checkCurrent()
        },
        {
            "id": "pickColor",
            "title": I18n.tr("Pick Color from Screen", "Dux Forge command"),
            "icon": "colorize",
            "shortcut": "Ctrl+Alt+C",
            "menu": false,
            "run": () => root.pickColor(false)
        },
        {
            "id": "nextProblem",
            "title": I18n.tr("Next Problem", "Dux Forge command that jumps to the next config problem"),
            "icon": "arrow_downward",
            "shortcut": "F8",
            "menu": false,
            "run": () => root.nextProblem()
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
        validate(target ?? checked, "manual");
    }

    function validate(config, reason) {
        checked = config;
        status = "running";
        if (validator.running) {
            _pending = {
                "config": config,
                "reason": reason
            };
            return;
        }
        _job = {
            "config": config,
            "reason": reason,
            "found": [],
            "patches": [],
            "rounds": 0,
            "next": null
        };
        _exited = false;
        validator.environment = Forge.environment(config);
        validator.command = Forge.command(config);
        validator.running = true;
    }

    function finish(exitCode, output) {
        const job = _job;
        const config = job.config;
        if (config.kind === "niri" && exitCode !== 0 && !_pending && job.rounds < Forge.niriRounds) {
            const latest = Forge.parseNiri(output, config.dir).problems;
            const patches = Forge.nextPatches(job.found, latest, config.dir);
            if (patches.length > 0) {
                job.found = job.found.concat(latest);
                job.patches = job.patches.concat(patches);
                job.rounds++;
                job.next = Forge.niriRound(config, job.patches);
                return;
            }
        }
        const parsed = Forge.parse(config.kind, output, config.dir, job.found);
        // Mango runs through sh, which reports a missing command as 127.
        if (exitCode === 127 && parsed.problems.length === 0) {
            complete({
                "status": "missing",
                "problems": [],
                "general": ""
            });
            return;
        }
        const general = parsed.general || (exitCode !== 0 && parsed.problems.length === 0 ? I18n.tr("The check failed with exit code %1.", "Dux Forge status").arg(exitCode) : "");
        complete({
            "status": parsed.problems.length > 0 || general ? "problems" : "ok",
            "problems": parsed.problems,
            "general": general
        });
    }

    function complete(result) {
        const job = _job;
        const results = Object.assign({}, _results);
        results[job.config.id] = result;
        _results = results;
        if (_pending || checked?.id !== job.config.id)
            return;
        showResult(result);
        report(job);
    }

    function showResult(result) {
        problems = result.problems;
        general = result.general;
        status = result.status;
    }

    function report(job) {
        const name = job.config.name;
        if (status === "problems") {
            if (job.reason === "manual" || showPanelOnProblems && job.reason === "save")
                showSidePanel();
            else if (job.reason === "save")
                ToastService.showWarning(I18n.tr("%1 found problems in its config.", "Dux Forge toast, %1 is niri, Hyprland or Mango").arg(name));
            return;
        }
        if (job.reason !== "manual" || sidePanelShown)
            return;
        if (status === "ok")
            ToastService.showInfo(I18n.tr("The %1 config is valid", "Dux Forge panel status, %1 is niri, Hyprland or Mango").arg(name));
        else if (status === "missing")
            ToastService.showWarning(I18n.tr("%1 is not installed, so the config cannot be checked", "Dux Forge panel status, %1 is niri, Hyprland or Mango").arg(name));
    }

    // Copies the document, so it only runs while the panel is shown.
    function scanDocument() {
        if (!sidePanelShown) {
            generated = false;
            fileColors = [];
            editingColor = "";
            return;
        }
        const text = editor?.getText() ?? "";
        generated = !!target && Forge.isGenerated(text);
        fileColors = text.length <= maxScanLength ? Forge.findColors(text, maxColors, target?.kind === "mango") : [];
        if (editingColor && !fileColors.some(c => c.color === editingColor))
            editingColor = "";
        if (checked && filePath === mainPath)
            dmsColorsIncluded = Forge.includesDmsColors(checked.kind, text);
    }

    function pickColor(forEdit) {
        if (picker.running)
            return;
        _pickForEdit = forEdit;
        picker.running = true;
    }

    function recolor(color, hex6) {
        const edit = Forge.recolor(editor?.getText() ?? "", color, hex6, target?.kind === "mango");
        if (!edit)
            return;
        editor.replaceRange(edit.start, edit.end, edit.text);
        editingColor = edit.color;
        scanDocument();
    }

    function nextProblem() {
        const sorted = (status === "problems" ? problems : []).filter(p => p.line > 0).sort((a, b) => a.file === b.file ? a.line - b.line : a.file < b.file ? -1 : 1);
        if (sorted.length === 0) {
            ToastService.showInfo(I18n.tr("No problems to show", "Dux Forge toast"));
            return;
        }
        const here = editor?.cursorLine ?? 0;
        const next = sorted.find(p => p.file > filePath || p.file === filePath && p.line > here) ?? sorted[0];
        editor?.openFile(next.file, next.line);
    }

    function applyFix(problem, value) {
        queueEdit(problem.file, problem.line, text => text ? Forge.fixEdit(text, problem, value) : null);
    }

    function addDmsColors() {
        const kind = checked.kind;
        const line = Forge.dmsColorsLine(kind, mainPath);
        queueEdit(mainPath, 0, text => {
            if (!text)
                return null;
            if (Forge.includesDmsColors(kind, text))
                return {
                    "start": 0,
                    "end": 0,
                    "text": ""
                };
            return {
                "start": text.length,
                "end": text.length,
                "text": (text.endsWith("\n") ? "" : "\n") + line + "\n"
            };
        });
    }

    function queueEdit(file, line, make) {
        _pendingEdit = {
            "file": file,
            "make": make
        };
        editor?.openFile(file, line);
        runPendingEdit();
    }

    // A tab opened for the edit can get its text after it becomes current.
    function runPendingEdit() {
        const job = _pendingEdit;
        if (!job || job.file !== filePath)
            return;
        const text = editor.getText();
        const edit = job.make(text);
        if (!edit && !text)
            return;
        _pendingEdit = null;
        if (!edit) {
            ToastService.showWarning(I18n.tr("The line changed since the check. Save to check it again.", "Dux Forge toast"));
            return;
        }
        editor.replaceRange(edit.start, edit.end, edit.text);
        scanDocument();
    }

    function shortPath(file) {
        const dir = checked?.dir ?? "";
        return dir && file.startsWith(dir + "/") ? file.slice(dir.length + 1) : file;
    }

    function hex(color) {
        return "#" + color.toString().slice(-6);
    }

    function followTarget() {
        if (!target || target.id === checked?.id)
            return;
        if (validator.running && _job?.config.id === target.id) {
            checked = target;
            status = "running";
            return;
        }
        const cached = _results[target.id];
        if (!cached) {
            validate(target, "open");
            return;
        }
        checked = target;
        if (validator.running)
            status = "running";
        else
            showResult(cached);
    }

    onTargetChanged: followTarget()
    onCheckedIdChanged: _mainToml = false
    onSidePanelShownChanged: scanDocument()

    Component.onCompleted: {
        loadSettings();
        scanDocument();
        followTarget();
    }

    property Connections _editorEvents: Connections {
        target: root.editor

        function onActiveDocumentChanged() {
            if (root._pendingEdit && root._pendingEdit.file !== root.filePath)
                root._pendingEdit = null;
            root.scanDocument();
            root.runPendingEdit();
        }

        function onDocumentSaved(path) {
            const config = Forge.detect(path);
            if (config && root.validateOnSave)
                root.validate(config, "save");
            if (path === root.filePath)
                root.scanDocument();
            if (path === root.mainPath)
                mainConfig.reload();
        }

        function onDocumentLoaded(path) {
            if (path !== root.filePath)
                return;
            root.scanDocument();
            root.runPendingEdit();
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
            if (!root._exited)
                root.complete({
                    "status": "missing",
                    "problems": [],
                    "general": ""
                });
            const next = root._pending;
            if (next) {
                root._pending = null;
                root.validate(next.config, next.reason);
                return;
            }
            const round = root._job?.next;
            if (round) {
                root._job.next = null;
                root._exited = false;
                command = round;
                running = true;
                return;
            }
            const cached = root.checked ? root._results[root.checked.id] : null;
            if (root.status === "running" && cached)
                root.showResult(cached);
        }
    }

    property FileView _dmsColorsFile: FileView {
        path: root.sidePanelShown && root.checked ? Forge.dmsColorsFile(root.checked) : ""
        printErrors: false
        onPathChanged: root.dmsColorsAvailable = false
        onLoaded: root.dmsColorsAvailable = true
    }

    property FileView _mainConfig: FileView {
        id: mainConfig

        path: root.mainPath
        printErrors: false
        onPathChanged: root.dmsColorsIncluded = false
        onLoaded: {
            if (root.checked)
                root.dmsColorsIncluded = Forge.includesDmsColors(root.checked.kind, text());
        }
        onLoadFailed: {
            if (root.checked?.kind === "mango")
                root._mainToml = true;
        }
    }

    property bool _pickForEdit: false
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
            if (root._pickForEdit)
                root.screenColorPicked(picked);
            else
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

                Rectangle {
                    id: card

                    readonly property string status: root.status
                    readonly property bool valid: status === "ok"
                    readonly property bool failed: status === "problems"

                    width: parent.width
                    implicitHeight: Math.max(badge.height, cardText.implicitHeight, recheck.visible ? recheck.height : 0) + Style.spacingS * 2
                    radius: Style.cornerRadiusL
                    color: Style.chipSurface

                    Rectangle {
                        id: badge

                        anchors.left: parent.left
                        anchors.leftMargin: Style.spacingS
                        anchors.verticalCenter: parent.verticalCenter
                        width: Style.buttonHeightXS
                        height: width
                        radius: Style.fullRadius(width, height)
                        color: card.valid ? Style.primary : card.failed ? Style.error : Style.secondaryContainer

                        Behavior on color {
                            enabled: !Style.reduceMotion && !Style.motionOff

                            DColorAnim {}
                        }

                        DIcon {
                            anchors.centerIn: parent
                            name: card.valid ? "check" : card.failed ? "priority_high" : card.status === "running" ? "hourglass_top" : card.status === "missing" ? "block" : "fact_check"
                            size: Style.iconSizeSmall
                            color: card.valid ? Style.onPrimary : card.failed ? Style.onError : Style.onSecondaryContainer
                        }
                    }

                    Column {
                        id: cardText

                        anchors.left: badge.right
                        anchors.right: recheck.visible ? recheck.left : parent.right
                        anchors.leftMargin: Style.spacingS
                        anchors.rightMargin: Style.spacingS
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Style.spacingXXS

                        StyledText {
                            width: parent.width
                            text: {
                                const name = root.checked?.name ?? "";
                                switch (card.status) {
                                case "running":
                                    return I18n.tr("Checking the %1 config…", "Dux Forge panel status, %1 is niri, Hyprland or Mango").arg(name);
                                case "ok":
                                    return I18n.tr("The %1 config is valid", "Dux Forge panel status, %1 is niri, Hyprland or Mango").arg(name);
                                case "missing":
                                    return I18n.tr("%1 not found", "Dux Forge status bar item, %1 is niri, Hyprland or Mango").arg(name);
                                case "problems":
                                    return I18n.tr("%1 rejects this config", "Dux Forge panel status, %1 is niri, Hyprland or Mango").arg(name);
                                }
                                return I18n.tr("No config open", "Dux Forge panel status");
                            }
                            color: Style.onSurface
                            font.pixelSize: Style.fontSizeMedium
                            font.weight: Style.fontWeightMedium
                            wrapMode: Text.WordWrap
                            horizontalAlignment: Text.AlignLeft
                        }

                        StyledText {
                            width: parent.width
                            visible: text !== ""
                            text: {
                                if (root.checked === null)
                                    return I18n.tr("Open a niri, Hyprland or Mango config. It is checked when you open it and every time you save.", "Dux Forge panel hint");
                                if (root.target === null)
                                    return I18n.tr("This file is not part of a config. Showing the last %1 config checked.", "Dux Forge panel hint, %1 is niri, Hyprland or Mango").arg(root.checked.name);
                                if (card.status === "missing")
                                    return I18n.tr("%1 is not installed, so the config cannot be checked", "Dux Forge panel status, %1 is niri, Hyprland or Mango").arg(root.checked.name);
                                if (!card.failed || root.problems.length === 0)
                                    return "";
                                return root.problems.length === 1 ? I18n.tr("1 problem", "Dux Forge status bar item") : I18n.tr("%1 problems", "Dux Forge status bar item").arg(root.problems.length);
                            }
                            color: card.failed ? Style.error : Style.onSurfaceVariant
                            font.pixelSize: Style.fontSizeSmall
                            wrapMode: Text.WordWrap
                            horizontalAlignment: Text.AlignLeft
                        }
                    }

                    DRefreshButton {
                        id: recheck

                        anchors.right: parent.right
                        anchors.rightMargin: Style.spacingXS
                        anchors.verticalCenter: parent.verticalCenter
                        visible: root.checked !== null
                        busy: card.status === "running"
                        iconColor: Style.onSurfaceVariant
                        tooltipText: I18n.tr("Check Config", "Dux Forge command that validates the compositor config")
                        onClicked: root.checkCurrent()
                    }
                }

                Notice {
                    visible: root.generated
                    icon: "warning"
                    text: I18n.tr("DMS writes this file. Your changes are replaced the next time the theme or settings change.", "Dux Forge panel warning on a generated file")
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
                            tooltipText: I18n.tr("Go to line %1", "Dux Forge problem tooltip").arg(modelData.line)
                            Accessible.name: modelData.message
                            onClicked: root.editor?.openFile(modelData.file, modelData.line)

                            Column {
                                id: problemColumn

                                anchors.left: parent.left
                                anchors.right: goIcon.left
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.leftMargin: Style.spacingM
                                anchors.rightMargin: Style.spacingS
                                spacing: Style.spacingXXS

                                StyledText {
                                    width: parent.width
                                    text: problem.modelData.found ? I18n.tr("Unknown value %1", "Dux Forge problem, %1 is the text from the config").arg(problem.modelData.found.startsWith("\"") ? problem.modelData.found : "`" + problem.modelData.found + "`") : problem.modelData.message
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

                                Flow {
                                    width: parent.width
                                    spacing: Style.spacingXS
                                    topPadding: Style.spacingXS
                                    visible: (problem.modelData.choices ?? []).length > 0

                                    Repeater {
                                        model: problem.modelData.choices ?? []

                                        DButton {
                                            required property string modelData

                                            variant: "outlined"
                                            buttonHeight: Style.buttonHeightXXS
                                            minimumWidth: 0
                                            text: modelData
                                            tooltipText: I18n.tr("Replace with %1", "Dux Forge fix tooltip, %1 is a value the compositor accepts").arg(modelData)
                                            onClicked: root.applyFix(problem.modelData, modelData)
                                        }
                                    }
                                }
                            }

                            DIcon {
                                id: goIcon

                                anchors.right: parent.right
                                anchors.rightMargin: Style.spacingS
                                anchors.verticalCenter: parent.verticalCenter
                                name: "chevron_right"
                                size: Style.iconSizeSmall
                                color: problem.supportingContentColor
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
                            selected: modelData.color === root.editingColor
                            enabled: root.filePath !== ""
                            tooltipText: I18n.tr("Edit %1", "Dux Forge color tooltip, %1 is the color as written").arg(modelData.key)
                            onClicked: root.editingColor = selected ? "" : modelData.color
                        }
                    }
                }

                Rectangle {
                    id: colorEditor

                    readonly property string key: root.editingColor
                    readonly property var entry: key ? root.fileColors.find(c => c.color === key) ?? null : null
                    property real hue: 0
                    property real saturation: 0
                    property real value: 0
                    readonly property color picked: Qt.hsva(hue, saturation, value, 1)
                    readonly property string pickedHex: root.hex(picked)
                    readonly property bool validHex: /^#?[0-9a-fA-F]{6}$/.test(hexField.text.trim())

                    function load(color) {
                        const c = Qt.color(color);
                        if (c.hsvHue >= 0)
                            hue = c.hsvHue;
                        saturation = c.hsvSaturation;
                        value = c.hsvValue;
                        hexField.text = pickedHex;
                    }

                    function applyHex() {
                        if (!validHex)
                            return;
                        const text = hexField.text.trim();
                        load(text.startsWith("#") ? text : "#" + text);
                    }

                    onKeyChanged: {
                        if (key)
                            load(key);
                    }
                    Component.onCompleted: {
                        if (key)
                            load(key);
                    }

                    visible: entry !== null
                    width: parent.width
                    implicitHeight: editorColumn.implicitHeight + Style.spacingM * 2
                    radius: Style.cornerRadiusL
                    color: Style.chipSurface

                    Connections {
                        target: root

                        function onScreenColorPicked(hex) {
                            colorEditor.load(hex);
                        }
                    }

                    Column {
                        id: editorColumn

                        x: Style.spacingM
                        y: Style.spacingM
                        width: parent.width - Style.spacingM * 2
                        spacing: Style.spacingS

                        Item {
                            width: parent.width
                            height: Math.max(closeEditor.height, swatches.height)

                            Row {
                                id: swatches

                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: Style.spacingXS

                                DColorSwatch {
                                    width: Style.iconSizeLarge
                                    height: width
                                    swatchColor: colorEditor.key || "transparent"
                                }

                                DIcon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    name: "arrow_forward"
                                    size: Style.iconSizeSmall
                                    color: Style.onSurfaceVariant
                                }

                                DColorSwatch {
                                    width: Style.iconSizeLarge
                                    height: width
                                    swatchColor: colorEditor.picked
                                }

                                StyledText {
                                    anchors.verticalCenter: parent.verticalCenter
                                    leftPadding: Style.spacingXS
                                    text: (colorEditor.entry?.count ?? 0) <= 1 ? I18n.tr("Used once", "Dux Forge color editor") : I18n.tr("Used %1 times", "Dux Forge color editor").arg(colorEditor.entry.count)
                                    color: Style.onSurfaceVariant
                                    font.pixelSize: Style.fontSizeSmall
                                }
                            }

                            DActionButton {
                                id: closeEditor

                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                iconName: "close"
                                iconSize: Style.iconSizeSmall
                                tooltipText: I18n.tr("Close")
                                onClicked: root.editingColor = ""
                            }
                        }

                        DSaturationValuePicker {
                            width: parent.width
                            height: width / 2
                            hue: colorEditor.hue
                            saturation: colorEditor.saturation
                            value: colorEditor.value
                            onColorChanged: (saturation, value) => {
                                colorEditor.saturation = saturation;
                                colorEditor.value = value;
                                hexField.text = colorEditor.pickedHex;
                            }
                        }

                        DSlider {
                            id: hueSlider

                            width: parent.width
                            minimum: 0
                            maximum: 360
                            fillColor: Style.onSurface
                            showValue: false
                            wheelEnabled: false
                            Accessible.name: I18n.tr("Hue", "Hue angle in the color picker")
                            onSliderValueChanged: value => {
                                colorEditor.hue = value / 360;
                                hexField.text = colorEditor.pickedHex;
                            }

                            trackGradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop {
                                    position: 0
                                    color: Qt.hsva(0, 1, 1, 1)
                                }
                                GradientStop {
                                    position: 1 / 6
                                    color: Qt.hsva(1 / 6, 1, 1, 1)
                                }
                                GradientStop {
                                    position: 2 / 6
                                    color: Qt.hsva(2 / 6, 1, 1, 1)
                                }
                                GradientStop {
                                    position: 3 / 6
                                    color: Qt.hsva(3 / 6, 1, 1, 1)
                                }
                                GradientStop {
                                    position: 4 / 6
                                    color: Qt.hsva(4 / 6, 1, 1, 1)
                                }
                                GradientStop {
                                    position: 5 / 6
                                    color: Qt.hsva(5 / 6, 1, 1, 1)
                                }
                                GradientStop {
                                    position: 1
                                    color: Qt.hsva(1, 1, 1, 1)
                                }
                            }

                            Binding {
                                target: hueSlider
                                property: "value"
                                value: Math.round(colorEditor.hue * 360)
                            }
                        }

                        Item {
                            width: parent.width
                            height: hexField.height

                            DTextField {
                                id: hexField

                                anchors.left: parent.left
                                anchors.right: pickButton.left
                                anchors.rightMargin: Style.spacingXS
                                font.family: Style.monoFontFamily
                                placeholderText: "#000000"
                                isError: !colorEditor.validHex
                                onAccepted: colorEditor.applyHex()
                                onEditingFinished: colorEditor.applyHex()
                            }

                            DActionButton {
                                id: pickButton

                                anchors.right: parent.right
                                anchors.verticalCenter: hexField.verticalCenter
                                iconName: "colorize"
                                enabled: !picker.running
                                tooltipText: I18n.tr("Pick from Screen", "Dux Forge panel button")
                                onClicked: root.pickColor(true)
                            }
                        }

                        Row {
                            anchors.right: parent.right
                            spacing: Style.spacingXS

                            DButton {
                                variant: "text"
                                buttonHeight: Style.buttonHeightXS
                                text: I18n.tr("Go to Line", "dialog title")
                                onClicked: root.editor?.openFile(root.filePath, colorEditor.entry.line)
                            }

                            DButton {
                                buttonHeight: Style.buttonHeightXS
                                text: (colorEditor.entry?.count ?? 0) > 1 ? I18n.tr("Replace All", "Dux Forge color editor button") : I18n.tr("Replace", "Dux Forge color editor button")
                                enabled: colorEditor.validHex && colorEditor.pickedHex !== root.hex(colorEditor.key || "#000000")
                                onClicked: root.recolor(colorEditor.key, colorEditor.pickedHex.slice(1))
                            }
                        }
                    }
                }

                SectionLabel {
                    text: I18n.tr("Theme Colors", "Dux Forge panel section")
                }

                Notice {
                    visible: root.dmsColorsIncluded
                    tone: "info"
                    icon: "wallpaper"
                    text: I18n.tr("This config uses the DMS colors, so they follow your wallpaper.", "Dux Forge panel note")
                }

                Notice {
                    visible: !root.dmsColorsIncluded && root.dmsColorsAvailable && Forge.dmsColorsLine(root.checked?.kind ?? "niri", root.mainPath) !== ""
                    tone: "info"
                    icon: "wallpaper"
                    text: I18n.tr("DMS can keep this config's colors in sync with your wallpaper.", "Dux Forge panel note")
                    actionText: I18n.tr("Use DMS Colors", "Dux Forge panel button")
                    onAction: root.addDmsColors()
                }

                Flow {
                    width: parent.width
                    spacing: Style.spacingXS
                    visible: !root.dmsColorsIncluded

                    Repeater {
                        model: root.themeColors

                        DColorButton {
                            required property var modelData

                            swatchColor: modelData.color
                            tooltipText: I18n.tr("Insert %1 (%2)", "Dux Forge theme color tooltip, %1 is the color role, %2 a hex color").arg(modelData.name).arg(root.hex(modelData.color))
                            onClicked: root.editor?.insertText(Forge.formatColor(root.target?.kind ?? "", root.hex(modelData.color)))
                        }
                    }
                }

                DButton {
                    variant: "tonal"
                    iconName: "colorize"
                    text: I18n.tr("Pick from Screen", "Dux Forge panel button")
                    busy: picker.running && !root._pickForEdit
                    onClicked: root.pickColor(false)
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
        // "error" or "info"
        property string tone: "error"
        property alias text: noticeText.text
        property string actionText: ""
        readonly property color contentColor: tone === "error" ? Style.onErrorContainer : Style.onSurfaceVariant

        signal action

        width: parent ? parent.width : 0
        implicitHeight: noticeColumn.implicitHeight + Style.spacingS * 2
        radius: Style.cornerRadiusM
        color: tone === "error" ? Style.errorContainer : Style.chipSurface

        DIcon {
            id: noticeIcon

            anchors.left: parent.left
            anchors.leftMargin: Style.spacingS
            anchors.top: parent.top
            anchors.topMargin: Style.spacingS
            name: notice.icon
            size: Style.iconSizeSmall
            color: notice.contentColor
        }

        Column {
            id: noticeColumn

            anchors.left: noticeIcon.right
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.leftMargin: Style.spacingS
            anchors.rightMargin: Style.spacingS
            anchors.topMargin: Style.spacingS
            spacing: Style.spacingS

            StyledText {
                id: noticeText

                width: parent.width
                color: notice.contentColor
                font.pixelSize: Style.fontSizeSmall
                wrapMode: Text.WordWrap
                horizontalAlignment: Text.AlignLeft
            }

            DButton {
                visible: notice.actionText !== ""
                variant: "tonal"
                buttonHeight: Style.buttonHeightXS
                text: notice.actionText
                onClicked: notice.action()
            }
        }
    }
}
