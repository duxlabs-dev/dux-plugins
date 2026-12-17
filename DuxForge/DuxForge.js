.pragma library

// Hyprland .conf files are skipped: --verify-config reads them as Lua and reports false errors.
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
    // Mango prefers config.conf over config.toml.
    return ["sh", "-c", "for f in \"$1/config.conf\" \"$1/config.toml\"; do [ -e \"$f\" ] && exec mango -p -c \"$f\"; done; exec mango -p -c \"$1/config.conf\"", "sh", target.dir];
}

// niri stops at the first syntax error, so later rounds check a temporary copy with the reported lines commented out.
const niriRoundScript = 'd=$(mktemp -d) || exit 125\n'
    + 'trap \'rm -rf "$d"\' EXIT\n'
    + 'trap \'exit 143\' HUP INT TERM\n'
    + 'cp -R "$1"/. "$d" || exit 125\n'
    + 'shift\n'
    + 'while [ $# -ge 2 ]; do\n'
    + '    f=$d/$1; n=$2; shift 2\n'
    + '    [ -f "$f" ] || continue\n'
    + '    awk -v n="$n" \'NR == n { o = gsub(/[{]/, "{"); c = gsub(/[}]/, "}"); if (o == c) $0 = "//" $0; else sub(/^[ \\t]*/, "&/-") } { print }\' "$f" > "$d/.dux-forge" && mv "$d/.dux-forge" "$f"\n'
    + 'done\n'
    + 'cd "$d" && niri validate -c config.kdl\n';

const niriRounds = 12;

function niriRound(target, patches) {
    return ["sh", "-c", niriRoundScript, "sh", target.dir].concat(patches);
}

// [file, line, ...] pairs for the next round, relative to the config folder; empty when a round found nothing new.
function nextPatches(found, latest, dir) {
    const patches = [];
    const seen = found.map(p => p.file + ":" + p.line);
    for (const p of latest) {
        const key = p.file + ":" + p.line;
        if (seen.includes(key) || !p.file.startsWith(dir + "/") || /^failed to parse included config/.test(p.message))
            continue;
        seen.push(key);
        patches.push(p.file.slice(dir.length + 1), String(p.line));
    }
    return patches;
}

// Keeps a check away from the running compositor's socket and error log.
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

// niri prints miette reports.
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
        const mark = marked(raw, lastSource);
        current = {
            "found": mark.text,
            "column": mark.column,
            "file": absolute(file, dir),
            "line": lastLine,
            "message": message,
            "cause": causes.length > 0 ? causes[causes.length - 1] : "",
            "label": ""
        };
        problems.push(current);
    }
    return {
        "problems": problems,
        "general": problems.length === 0 ? general : ""
    };
}

// The source text a miette underline points at, and its column in the line.
function marked(marker, source) {
    const start = marker.search(/[─┬▲]/);
    if (start < 0)
        return {
            "text": "",
            "column": -1
        };
    let end = start;
    while (end < marker.length && /[─┬▲]/.test(marker[end]))
        end++;
    const raw = source.slice(start, end);
    const text = raw.trim();
    return {
        "text": text,
        "column": start + raw.search(/\S/) - (source.indexOf("│") + 2)
    };
}

// The values niri accepts, when its message lists all of them.
function choices(message) {
    if (/^expected one of /.test(message) && !/ others?$/.test(message))
        return (message.match(/`[^`]+`/g) ?? []).map(v => v.slice(1, -1));
    const m = message.match(/can be ((?:"[^"]+"(?:,\s*|\s+or\s+)?)+)$/);
    return m ? m[1].match(/"[^"]+"/g).map(v => v.slice(1, -1)) : [];
}

// One row per file and line, without include errors the included file already reports.
function tidy(problems) {
    const shown = problems.filter(p => !/^failed to parse included config/.test(p.message) || !problems.some(o => o.file !== p.file));
    const rows = [];
    for (const p of shown) {
        const text = p.cause && p.cause !== p.message ? p.cause : p.message;
        const options = p.found && p.found.length <= 48 ? choices(p.message) : [];
        const unknown = options.length > 0 || /^expected .*one of \d+ others?$/.test(p.message) && !!p.found && p.found.length <= 48;
        const fix = {
            "found": unknown ? p.found : "",
            "column": unknown ? p.column : -1,
            "choices": options
        };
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
                "fix": fix,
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
            row.fix = fix;
            row.primary = true;
        } else if (capitalize(text) !== row.message) {
            row.details.push(capitalize(text));
        }
    }
    return rows.map(r => ({
                "file": r.file,
                "line": r.line,
                "message": r.message,
                "found": r.fix.found,
                "column": r.fix.column,
                "choices": r.fix.choices,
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

// Mango prints [ERROR] and [WARN] blocks, each with a file and line.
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

// earlier: raw problems from earlier niri rounds.
function parse(kind, output, dir, earlier) {
    const result = kind === "niri" ? parseNiri(output, dir) : kind === "mango" ? parseMango(output) : parseHyprland(output, dir);
    const all = (earlier ?? []).concat(result.problems);
    const main = dir + "/config.kdl";
    const problems = tidy(all);
    if (earlier?.length > 0)
        problems.sort((a, b) => (a.file !== main) - (b.file !== main) || a.file.localeCompare(b.file) || a.line - b.line);
    return {
        "problems": problems,
        "general": all.length === 0 ? result.general : ""
    };
}

// DMS writes these files on every theme or settings change, so edits to them do not last.
function isGenerated(text) {
    return /^\s*(\/\/|--|#)\s*!?\s*Auto-generated/i.test(text.slice(0, 400));
}

function hex2(n) {
    return Math.max(0, Math.min(255, Math.round(n))).toString(16).padStart(2, "0");
}

// CSS hex (#rgb to #rrggbbaa) to a QML color string.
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

// withZeroX reads Mango's 0xrrggbbaa, which elsewhere is usually a plain number.
function colorPattern(withZeroX) {
    const css = /#(?:[0-9a-fA-F]{8}|[0-9a-fA-F]{6}|[0-9a-fA-F]{3,4})\b|rgba?\(\s*(?:[0-9a-fA-F]{8}|[0-9a-fA-F]{6})\s*\)|rgba?\(\s*\d{1,3}\s*,\s*\d{1,3}\s*,\s*\d{1,3}\s*(?:,\s*[\d.]+\s*)?\)/.source;
    return new RegExp(withZeroX ? css + /|0x[0-9a-fA-F]{8}\b/.source : css, "g");
}

// Skips issue numbers and entities such as "fix#123" or "&#123;".
function standalone(text, index) {
    return index === 0 || !/[\w&]/.test(text[index - 1]);
}

function findColors(text, limit, withZeroX) {
    const found = new Map();
    const pattern = colorPattern(withZeroX);
    let line = 1;
    let scanned = 0;
    let m;
    while ((m = pattern.exec(text)) !== null) {
        for (let i = text.indexOf("\n", scanned); i !== -1 && i < m.index; i = text.indexOf("\n", i + 1))
            line++;
        scanned = m.index;
        if (!standalone(text, m.index))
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

// A color as written with its red, green and blue replaced by hex6, keeping its form, alpha and case.
function rewriteColor(written, hex6) {
    const upper = /[A-F]/.test(written) && !/[a-f]/.test(written);
    const digits = upper ? hex6.toUpperCase() : hex6;
    if (written.startsWith("#")) {
        const h = written.slice(1);
        if (h.length === 4)
            return "#" + digits + h[3] + h[3];
        return "#" + digits + (h.length === 8 ? h.slice(6) : "");
    }
    if (written.startsWith("0x"))
        return "0x" + digits + written.slice(8);
    const open = written.indexOf("(") + 1;
    const inner = written.slice(open, -1).trim();
    if (!inner.includes(","))
        return written.slice(0, open) + digits + (inner.length === 8 ? inner.slice(6) : "") + ")";
    const parts = inner.split(",").map(p => p.trim());
    const rgb = [0, 2, 4].map(i => parseInt(hex6.slice(i, i + 2), 16));
    return written.slice(0, open) + rgb.concat(parts.slice(3)).join(inner.includes(", ") ? ", " : ",") + ")";
}

// One edit that rewrites every use of a QML color in text, or null when it is gone.
function recolor(text, color, hex6, withZeroX) {
    const pattern = colorPattern(withZeroX);
    const uses = [];
    let m;
    while ((m = pattern.exec(text)) !== null)
        if (standalone(text, m.index) && toQml(m[0]) === color)
            uses.push({
                "start": m.index,
                "end": m.index + m[0].length,
                "text": rewriteColor(m[0], hex6)
            });
    if (uses.length === 0)
        return null;
    let out = "";
    let at = uses[0].start;
    for (const u of uses) {
        out += text.slice(at, u.start) + u.text;
        at = u.end;
    }
    return {
        "start": uses[0].start,
        "end": at,
        "text": out,
        "color": toQml(uses[0].text)
    };
}

// The edit that puts value where a problem's found text is, or null when the line changed.
function fixEdit(text, problem, value) {
    let start = 0;
    for (let line = 1; line < problem.line; line++) {
        start = text.indexOf("\n", start) + 1;
        if (start === 0)
            return null;
    }
    const lineEnd = text.indexOf("\n", start);
    const lineText = text.slice(start, lineEnd < 0 ? text.length : lineEnd);
    let column = problem.column;
    if (lineText.substr(column, problem.found.length) !== problem.found)
        column = lineText.indexOf(problem.found);
    if (column < 0)
        return null;
    return {
        "start": start + column,
        "end": start + column + problem.found.length,
        "text": problem.found.startsWith("\"") ? JSON.stringify(value) : value
    };
}

const dmsColors = {
    "niri": {
        "file": "dms/colors.kdl",
        "line": "include \"dms/colors.kdl\"",
        "pattern": /^\s*include\s+"(?:\.\/)?dms\/colors\.kdl"/m
    },
    "hyprland": {
        "file": "dms/colors.lua",
        "line": "require(\"dms.colors\")",
        "pattern": /^\s*require\s*\(?\s*["']dms\.colors["']/m
    },
    "mango": {
        "file": "dms/colors.conf",
        "line": "source=./dms/colors.conf",
        "pattern": /^\s*(?:source\s*=\s*)?\[?\s*["']?(?:\.\/)?dms\/colors\.conf/m
    }
};

// The file that pulls in the DMS colors: Mango's config.conf when it exists, else config.toml.
function mainFile(target, toml) {
    if (target.kind === "mango")
        return target.dir + (toml ? "/config.toml" : "/config.conf");
    return target.id;
}

function dmsColorsFile(target) {
    return target.dir + "/" + dmsColors[target.kind].file;
}

function includesDmsColors(kind, text) {
    return dmsColors[kind].pattern.test(text);
}

// The line that pulls in the DMS colors, or "" where a line cannot be appended, as in Mango's TOML.
function dmsColorsLine(kind, file) {
    return file.endsWith(".toml") ? "" : dmsColors[kind].line;
}
