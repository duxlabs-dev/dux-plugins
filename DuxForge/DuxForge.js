.pragma library

// The compositor config a file belongs to, from its path, or null. id names the config: every file
// of one config shares it.
// Hyprland is Lua only: `Hyprland --verify-config` reads an explicit .conf as Lua and reports false errors.
function detect(path) {
    if (!path)
        return null;
    let m = path.match(/^(.*\/niri)\/[^]*\.kdl$/);
    if (m)
        return {
            "kind": "niri",
            "name": "niri",
            "dir": m[1],
            "id": m[1] + "/config.kdl"
        };
    m = path.match(/^(.*\/hypr)\/[^]*\.lua$/);
    if (m)
        return {
            "kind": "hyprland",
            "name": "Hyprland",
            "dir": m[1],
            "id": m[1] + "/hyprland.lua"
        };
    m = path.match(/^(.*\/mango)\/[^]*\.(?:conf|toml)$/);
    if (m)
        return {
            "kind": "mango",
            "name": "Mango",
            "dir": m[1],
            "id": m[1] + "/config"
        };
    return null;
}

function command(target) {
    if (target.kind === "niri")
        return ["niri", "validate", "-c", target.id];
    if (target.kind === "hyprland")
        return ["Hyprland", "--verify-config", "-c", target.id];
    // Mango loads config.conf, or config.toml when there is none. Without -c it would only look in ~/.config/mango.
    return ["sh", "-c", "for f in \"$1/config.conf\" \"$1/config.toml\"; do [ -e \"$f\" ] && exec mango -p -c \"$f\"; done; exec mango -p -c \"$1/config.conf\"", "sh", target.dir];
}

// Hyprland would bind its socket for a running instance. Mango rewrites the error log its running
// instance shows unless XDG_RUNTIME_DIR is unset, which moves the log to /tmp.
function environment(target) {
    const env = {
        "NO_COLOR": "1",
        "HYPRLAND_INSTANCE_SIGNATURE": null
    };
    if (target.kind === "mango")
        env["XDG_RUNTIME_DIR"] = null;
    return env;
}

function stripAnsi(text) {
    return text.replace(/\x1b\[[0-9;]*[A-Za-z]/g, "");
}

function absolute(file, dir) {
    return file.startsWith("/") ? file : dir + "/" + file;
}

// niri prints miette reports: "Error: × message", maybe wrapped onto "│" lines and followed by
// "├─▶"/"╰─▶" causes, then a "╭─[file:line:col]" snippet whose numbered source lines precede a
// "·" line underlining the offending text, and a "╰── label" line.
function parseNiri(output, dir) {
    const problems = [];
    let current = null;
    let message = "";
    let causes = [];
    let file = "";
    let lastLine = 0;
    let lastSource = "";
    let general = "";
    for (const raw of stripAnsi(output).split("\n")) {
        const head = raw.match(/^(?:Error:)?\s*×\s+(.*)$/);
        if (head) {
            message = head[1].trim();
            causes = [];
            file = "";
            current = null;
            if (!general)
                general = message;
            continue;
        }
        const snippet = raw.match(/╭─\[(.+):(\d+):(\d+)\]/);
        if (snippet) {
            file = snippet[1];
            lastLine = parseInt(snippet[2]);
            continue;
        }
        if (!file) {
            const cause = raw.match(/^\s*[├╰]─▶\s*(.*)$/);
            if (cause) {
                causes.push(cause[1].trim());
                continue;
            }
            const more = raw.match(/^\s*│\s?(.*)$/);
            if (more && causes.length > 0)
                causes[causes.length - 1] += " " + more[1].trim();
            else if (more)
                message += " " + more[1].trim();
            continue;
        }
        const source = raw.match(/^\s*(\d+)\s│/);
        if (source && !current) {
            lastLine = parseInt(source[1]);
            lastSource = raw;
            continue;
        }
        if (!/^\s*·/.test(raw))
            continue;
        const label = raw.match(/╰──\s*(.*)$/);
        if (current) {
            if (label && !current.label)
                current.label = label[1].trim();
            continue;
        }
        current = {
            "file": absolute(file, dir),
            "line": lastLine,
            "message": message,
            "cause": causes.length > 0 ? causes[causes.length - 1] : "",
            "found": marked(raw, lastSource),
            "label": ""
        };
        problems.push(current);
    }
    return {
        "problems": problems,
        "general": problems.length === 0 ? general : ""
    };
}

// The source text above a miette "·" line's underline: both lines share the same columns.
function marked(marker, source) {
    const start = marker.search(/[─┬▲]/);
    if (start < 0)
        return "";
    let end = start;
    while (end < marker.length && /[─┬▲]/.test(marker[end]))
        end++;
    return source.slice(start, end).trim();
}

// One row per file and line. The include line's "failed to parse included config" goes when the
// included file's own errors are listed, and a list of allowed values becomes "unknown value".
function tidy(problems) {
    const shown = problems.filter(p => !/^failed to parse included config/.test(p.message) || !problems.some(o => o.file !== p.file));
    const rows = [];
    for (const p of shown) {
        const text = p.cause && p.cause !== p.message ? p.cause : p.message;
        const unknown = /^expected .*one of \d+ others?$/.test(p.message) && !!p.found && p.found.length <= 48;
        const row = rows.find(r => r.file === p.file && r.line === p.line);
        if (row)
            for (const o of p.also ?? [])
                if (!row.also.some(a => a.file === o.file && a.line === o.line))
                    row.also.push(o);
        if (!row) {
            rows.push({
                "file": p.file,
                "line": p.line,
                "message": capitalize(text),
                "found": unknown ? p.found : "",
                "details": [],
                "also": p.also ?? [],
                "primary": p.label !== "node starts here"
            });
            continue;
        }
        // A node-start marker is the vaguer of two reports on one line.
        if (!row.primary && p.label !== "node starts here") {
            row.details.unshift(row.message);
            row.message = capitalize(text);
            row.found = unknown ? p.found : "";
            row.primary = true;
        } else if (capitalize(text) !== row.message) {
            row.details.push(capitalize(text));
        }
    }
    return rows.map(r => ({
                "file": r.file,
                "line": r.line,
                "message": r.message,
                "found": r.found,
                "detail": r.details.filter((d, i, all) => d !== r.message && all.indexOf(d) === i).join(" · "),
                "also": r.also
            }));
}

function capitalize(text) {
    return text ? text[0].toUpperCase() + text.slice(1) : text;
}

// Hyprland prints "path:line: message" lines after "Config parsing result:", or "config ok".
function parseHyprland(output, dir) {
    const text = stripAnsi(output);
    const start = text.indexOf("Config parsing result:");
    const body = start >= 0 ? text.slice(start) : text;
    const problems = [];
    for (const raw of body.split("\n")) {
        const m = raw.match(/^\s*(\/[^:]+):(\d+):\s*(.+)$/);
        if (m)
            problems.push({
                "file": m[1],
                "line": parseInt(m[2]),
                "message": m[3].trim()
            });
    }
    let general = "";
    if (problems.length === 0 && !/^\s*config ok\s*$/m.test(body))
        general = body.split("\n").map(l => l.trim()).filter(l => l && !l.startsWith("=")).join(" ");
    return {
        "problems": problems,
        "general": general
    };
}

// Mango prints "[ERROR]: message", then "╰─[Index] /path:line" and the line. A key binding
// conflict is a "[WARN]" followed by a 'File "/path", line N' for each binding.
function parseMango(output) {
    const problems = [];
    let message = "";
    let error = false;
    let general = "";
    let conflict = [];
    const flush = () => {
        for (const p of conflict)
            p.also = conflict.filter(o => o !== p).map(o => ({
                            "file": o.file,
                            "line": o.line
                        }));
        conflict = [];
    };
    for (const raw of stripAnsi(output).split("\n")) {
        const head = raw.match(/^\[(ERROR|WARN)\]:\s*(.*?):?\s*$/);
        if (head) {
            flush();
            message = head[2];
            error = head[1] === "ERROR";
            if (error && !general)
                general = message;
            continue;
        }
        const index = raw.match(/╰─\[Index\]\s*(.+):(\d+)\s*$/);
        if (index) {
            problems.push({
                "file": index[1],
                "line": parseInt(index[2]),
                "message": message
            });
            continue;
        }
        const binding = raw.match(/^\s*File "(.+)", line (\d+)\s*$/);
        if (binding) {
            const p = {
                "file": binding[1],
                "line": parseInt(binding[2]),
                "message": message
            };
            problems.push(p);
            conflict.push(p);
        }
    }
    flush();
    return {
        "problems": problems,
        "general": problems.length === 0 ? general : ""
    };
}

function parse(kind, output, dir) {
    const result = kind === "niri" ? parseNiri(output, dir) : kind === "mango" ? parseMango(output) : parseHyprland(output, dir);
    return {
        "problems": tidy(result.problems),
        "general": result.general
    };
}

// DMS writes these files on every theme or settings change, so edits to them do not last.
function isGenerated(text) {
    return /^\s*(\/\/|--|#)\s*!?\s*Auto-generated/i.test(text.slice(0, 400));
}

function hex2(n) {
    return Math.max(0, Math.min(255, Math.round(n))).toString(16).padStart(2, "0");
}

// "#rgb", "#rgba", "#rrggbb" or "#rrggbbaa" (CSS order) to a QML color string ("#aarrggbb" when translucent).
function cssHexToQml(hex) {
    let h = hex.slice(1).toLowerCase();
    if (h.length === 3 || h.length === 4)
        h = h.split("").map(c => c + c).join("");
    if (h.length === 6)
        return "#" + h;
    if (h.length === 8)
        return h.slice(6) === "ff" ? "#" + h.slice(0, 6) : "#" + h.slice(6) + h.slice(0, 6);
    return "";
}

// Distinct colors in a text: [{key, color, line, count}], key as written once normalized, line 1-based.
// withZeroX also reads Mango's 0xrrggbbaa, which elsewhere is more often a plain number.
function findColors(text, limit, withZeroX) {
    const found = new Map();
    const css = /#(?:[0-9a-fA-F]{8}|[0-9a-fA-F]{6}|[0-9a-fA-F]{3,4})\b|rgba?\(\s*(?:[0-9a-fA-F]{8}|[0-9a-fA-F]{6})\s*\)|rgba?\(\s*\d{1,3}\s*,\s*\d{1,3}\s*,\s*\d{1,3}\s*(?:,\s*[\d.]+\s*)?\)/.source;
    const pattern = new RegExp(withZeroX ? css + /|0x[0-9a-fA-F]{8}\b/.source : css, "g");
    let line = 1;
    let scanned = 0;
    let m;
    while ((m = pattern.exec(text)) !== null) {
        for (let i = text.indexOf("\n", scanned); i !== -1 && i < m.index; i = text.indexOf("\n", i + 1))
            line++;
        scanned = m.index;
        // Skips issue numbers and entities such as "fix#123" or "&#123;".
        if (m.index > 0 && /[\w&]/.test(text[m.index - 1]))
            continue;
        const color = toQml(m[0]);
        if (!color)
            continue;
        const entry = found.get(color);
        if (entry) {
            entry.count++;
            continue;
        }
        if (found.size >= limit)
            continue;
        found.set(color, {
            "key": m[0],
            "color": color,
            "line": line,
            "count": 1
        });
    }
    return Array.from(found.values());
}

function toQml(written) {
    if (written.startsWith("#"))
        return cssHexToQml(written);
    if (written.startsWith("0x"))
        return cssHexToQml("#" + written.slice(2));
    const inner = written.slice(written.indexOf("(") + 1, -1).trim();
    if (!inner.includes(","))
        return cssHexToQml("#" + inner);
    const parts = inner.split(",").map(p => parseFloat(p));
    if (parts.slice(0, 3).some(v => isNaN(v) || v > 255))
        return "";
    const alpha = parts.length > 3 ? hex2(parts[3] * 255) : "ff";
    return cssHexToQml("#" + hex2(parts[0]) + hex2(parts[1]) + hex2(parts[2]) + alpha);
}

// How a picked "#rrggbb" is written in the target config.
function formatColor(kind, hex) {
    if (kind === "hyprland")
        return "rgb(" + hex.slice(1) + ")";
    if (kind === "mango")
        return "0x" + hex.slice(1) + "ff";
    return hex;
}
