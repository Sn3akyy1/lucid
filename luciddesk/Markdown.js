.pragma library

// A markdown file as a list of blocks, and back. The editor shows one block
// per heading, paragraph, list item, task, quote, code fence, table or rule,
// each already formatted, so nobody has to know the syntax. What a block holds
// inline (bold, links...) stays markdown in `md`. Anything the blocks don't
// model is kept as it was: front matter verbatim, and a line we don't
// recognise becomes a paragraph with its text untouched.

var LIST_KINDS = ["bullet", "number", "todo"];

var seq = 0;
function newId() {
    seq += 1;
    return "b" + seq + "-" + Date.now().toString(36);
}

function block(type, md, extra) {
    var b = { "id": newId(), "type": type, "md": md || "" };
    if (extra)
        for (var k in extra) b[k] = extra[k];
    return b;
}

function indentOf(spaces) {
    // a tab or two spaces is one level, four spaces also count as one in many files
    var n = spaces.replace(/\t/g, "  ").length;
    return Math.min(4, Math.floor(n / 2));
}

function isTableRow(line) {
    return /^\s*\|.*\|\s*$/.test(line);
}

function isTableRule(line) {
    return /^\s*\|?\s*:?-{2,}:?\s*(\|\s*:?-{2,}:?\s*)*\|?\s*$/.test(line) && line.indexOf("-") >= 0;
}

function splitRow(line) {
    var s = line.trim();
    if (s.charAt(0) === "|") s = s.substring(1);
    if (s.charAt(s.length - 1) === "|" && s.charAt(s.length - 2) !== "\\") s = s.substring(0, s.length - 1);
    var cells = [];
    var cur = "";
    for (var i = 0; i < s.length; i++) {
        var c = s.charAt(i);
        if (c === "\\" && s.charAt(i + 1) === "|") {
            cur += "|";
            i++;
        } else if (c === "|") {
            cells.push(cur.trim());
            cur = "";
        } else {
            cur += c;
        }
    }
    cells.push(cur.trim());
    return cells;
}

function parse(text) {
    var lines = String(text || "").replace(/\r\n?/g, "\n").split("\n");
    var out = [];
    var i = 0;
    var m;

    // front matter, Obsidian's properties, kept byte for byte
    if (lines[0] === "---") {
        for (var j = 1; j < lines.length; j++) {
            if (lines[j] === "---" || lines[j] === "...") {
                out.push(block("front", lines.slice(1, j).join("\n")));
                i = j + 1;
                break;
            }
        }
    }

    var para = [];
    function flush() {
        if (para.length > 0) {
            out.push(block("p", para.join(" ")));
            para = [];
        }
    }

    for (; i < lines.length; i++) {
        var line = lines[i];
        if (/^\s*$/.test(line)) {
            flush();
            continue;
        }
        if ((m = /^\s*(```+|~~~+)\s*(\S*)\s*$/.exec(line))) {
            flush();
            var fence = m[1];
            var body = [];
            i++;
            while (i < lines.length && lines[i].trim().indexOf(fence) !== 0) {
                body.push(lines[i]);
                i++;
            }
            out.push(block("code", body.join("\n"), { "lang": m[2] }));
            continue;
        }
        if ((m = /^(#{1,6})\s+(.*?)\s*#*\s*$/.exec(line))) {
            flush();
            var level = Math.min(3, m[1].length);
            out.push(block("h" + level, m[2]));
            continue;
        }
        if (/^\s{0,3}([-*_])(\s*\1){2,}\s*$/.test(line)) {
            flush();
            out.push(block("hr", ""));
            continue;
        }
        if (isTableRow(line) && i + 1 < lines.length && isTableRule(lines[i + 1])) {
            flush();
            var rows = [splitRow(line)];
            i += 2;
            while (i < lines.length && isTableRow(lines[i])) {
                rows.push(splitRow(lines[i]));
                i++;
            }
            i--;
            var cols = 0;
            for (var r = 0; r < rows.length; r++) cols = Math.max(cols, rows[r].length);
            for (r = 0; r < rows.length; r++) while (rows[r].length < cols) rows[r].push("");
            out.push(block("table", "", { "rows": rows }));
            continue;
        }
        if ((m = /^(\s*)[-*+]\s+\[([ xX])\]\s?(.*)$/.exec(line))) {
            flush();
            out.push(block("todo", m[3], { "checked": m[2] !== " ", "indent": indentOf(m[1]) }));
            continue;
        }
        if ((m = /^(\s*)[-*+]\s+(.*)$/.exec(line))) {
            flush();
            out.push(block("bullet", m[2], { "indent": indentOf(m[1]) }));
            continue;
        }
        if ((m = /^(\s*)\d+[.)]\s+(.*)$/.exec(line))) {
            flush();
            out.push(block("number", m[2], { "indent": indentOf(m[1]) }));
            continue;
        }
        if ((m = /^\s*>\s?(.*)$/.exec(line))) {
            flush();
            var quote = [m[1]];
            while (i + 1 < lines.length && (m = /^\s*>\s?(.*)$/.exec(lines[i + 1]))) {
                quote.push(m[1]);
                i++;
            }
            out.push(block("quote", quote.join(" ").trim()));
            continue;
        }
        para.push(line.trim());
    }
    flush();
    if (out.length === 0 || (out.length === 1 && out[0].type === "front"))
        out.push(block("p", ""));
    return out;
}

function cell(md) {
    return String(md || "").replace(/\|/g, "\\|").replace(/\n/g, " ");
}

function serialize(blocks) {
    var parts = [];
    var counters = {};
    var prev = null;
    for (var i = 0; i < blocks.length; i++) {
        var b = blocks[i];
        // an empty line left to type on is not written
        if (b.type === "p" && String(b.md).trim() === "")
            continue;

        var lead = "  ".repeat(b.indent || 0);
        var s;
        if (b.type !== "number")
            counters = {};
        switch (b.type) {
        case "front":
            s = "---\n" + b.md + "\n---";
            break;
        case "h1":
        case "h2":
        case "h3":
            s = "#".repeat(Number(b.type.charAt(1))) + " " + b.md;
            break;
        case "bullet":
            s = lead + "- " + b.md;
            break;
        case "number":
            var lvl = b.indent || 0;
            for (var k in counters) if (Number(k) > lvl) delete counters[k];
            counters[lvl] = (counters[lvl] || 0) + 1;
            s = lead + counters[lvl] + ". " + b.md;
            break;
        case "todo":
            s = lead + "- [" + (b.checked ? "x" : " ") + "] " + b.md;
            break;
        case "quote":
            s = "> " + b.md;
            break;
        case "code":
            s = "```" + (b.lang || "") + "\n" + b.md + "\n```";
            break;
        case "hr":
            s = "---";
            break;
        case "table":
            var rows = b.rows || [[""]];
            var lines = [];
            for (var r = 0; r < rows.length; r++) {
                lines.push("| " + rows[r].map(cell).join(" | ") + " |");
                if (r === 0)
                    lines.push("|" + rows[0].map(function () { return " --- "; }).join("|") + "|");
            }
            s = lines.join("\n");
            break;
        default:
            s = b.md;
        }
        if (prev !== null) {
            var tight = LIST_KINDS.indexOf(prev.type) >= 0 && LIST_KINDS.indexOf(b.type) >= 0;
            parts.push(tight ? "\n" : "\n\n");
        }
        parts.push(s);
        prev = b;
    }
    // a lone empty paragraph is an empty file
    var text = parts.join("");
    return text.trim() === "" ? "" : text.replace(/\s+$/, "") + "\n";
}

// Qt's markdown writer wraps a paragraph at 80 columns and ends it with a
// blank line; a block is one paragraph, so its lines go back together
function cleanInline(md) {
    return String(md || "").replace(/\s+$/, "").replace(/\s*\n\s*/g, " ");
}

// markers typed by hand come out of Qt escaped; unescaped, they format
function unescapeMarks(md) {
    return String(md || "").replace(/\\([*_`~\[\]()])/g, "$1");
}

function hasTypedMarks(md) {
    return /\\[*_`~\[\]]/.test(String(md || ""));
}

// what typing at the start of an empty-ish paragraph turns it into
var SHORTCUTS = [
    { "re": /^###\s$/, "type": "h3" },
    { "re": /^##\s$/, "type": "h2" },
    { "re": /^#\s$/, "type": "h1" },
    { "re": /^[-*+]\s\[[ xX]?\]\s$/, "type": "todo" },
    { "re": /^\[[ xX]?\]\s$/, "type": "todo" },
    { "re": /^[-*+]\s$/, "type": "bullet" },
    { "re": /^\d+[.)]\s$/, "type": "number" },
    { "re": /^>\s$/, "type": "quote" },
    { "re": /^```$/, "type": "code" },
    { "re": /^---$/, "type": "hr" }
];

// the prefix typed so far (plain text up to the cursor), and the block it asks for
function shortcutFor(prefix) {
    for (var i = 0; i < SHORTCUTS.length; i++) {
        if (SHORTCUTS[i].re.test(prefix))
            return SHORTCUTS[i].type;
    }
    return "";
}
