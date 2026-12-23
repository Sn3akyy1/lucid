.pragma library

// Arithmetic for a line that ends in "=": numbers, + - * / ^ %, parentheses,
// × and ÷, and a decimal comma. Its own little parser, never eval: a note can
// hold anything, and only sums are worked out. Returns "" for anything else.

function tokens(src) {
    var out = [];
    var s = src.replace(/×/g, "*").replace(/÷/g, "/").replace(/\s+/g, "");
    var i = 0;
    while (i < s.length) {
        var c = s.charAt(i);
        var m = /^(\d+(?:[.,]\d+)?|[.,]\d+)/.exec(s.substring(i));
        if (m) {
            out.push({ "n": parseFloat(m[1].replace(",", ".")) });
            i += m[1].length;
        } else if ("+-*/^%()".indexOf(c) >= 0) {
            out.push({ "op": c });
            i++;
        } else {
            return null;
        }
    }
    return out;
}

function evaluate(src) {
    var t = tokens(src);
    if (!t || t.length === 0)
        return null;

    var pos = 0;
    function peek() { return t[pos]; }
    function isOp(o) { return t[pos] && t[pos].op === o; }

    // expr := term (("+"|"-") term)*
    function expr() {
        var v = term();
        while (v !== null && (isOp("+") || isOp("-"))) {
            var o = t[pos++].op;
            var r = term();
            if (r === null) return null;
            v = o === "+" ? v + r : v - r;
        }
        return v;
    }
    // term := power (("*"|"/") power)*
    function term() {
        var v = power();
        while (v !== null && (isOp("*") || isOp("/"))) {
            var o = t[pos++].op;
            var r = power();
            if (r === null) return null;
            v = o === "*" ? v * r : v / r;
        }
        return v;
    }
    // power := unary ("^" power)?
    function power() {
        var v = unary();
        if (v !== null && isOp("^")) {
            pos++;
            var r = power();
            if (r === null) return null;
            v = Math.pow(v, r);
        }
        return v;
    }
    // unary := "-" unary | atom "%"?
    function unary() {
        if (isOp("-")) { pos++; var u = unary(); return u === null ? null : -u; }
        if (isOp("+")) { pos++; return unary(); }
        var v = atom();
        while (v !== null && isOp("%")) { pos++; v = v / 100; }
        return v;
    }
    function atom() {
        var k = peek();
        if (!k) return null;
        if (k.n !== undefined) { pos++; return k.n; }
        if (k.op === "(") {
            pos++;
            var v = expr();
            if (!isOp(")")) return null;
            pos++;
            return v;
        }
        return null;
    }

    var v = expr();
    if (v === null || pos !== t.length || !isFinite(v))
        return null;
    return v;
}

function format(v) {
    var r = Math.round(v * 1e10) / 1e10;
    return String(r);
}

// the line before the cursor, if it is a sum waiting for its answer
function answerFor(line) {
    var m = /^(.*[\d)%])\s*=\s*$/.exec(line);
    if (!m || !/[+\-*/^×÷%]/.test(m[1]))
        return "";
    var v = evaluate(m[1]);
    if (v === null)
        return "";
    // an answer written the way the sum was
    var out = format(v);
    return /\d,\d/.test(m[1]) ? out.replace(".", ",") : out;
}
