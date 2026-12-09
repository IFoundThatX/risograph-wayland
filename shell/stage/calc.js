.pragma library

// The launcher's calculator ("=2^10", "=0xff + 1", "=sqrt(2)*pi"): a small
// recursive-descent parser. Never eval(): what is typed is data.
//
//   expr   := term (("+" | "-") term)*
//   term   := power (("*" | "/" | "%") power)*
//   power  := unary ("^" power)?
//   unary  := ("-" | "+") unary | call
//   call   := name "(" expr ")" | atom
//   atom   := number | "(" expr ")" | constant

var FUNCS = {
    sqrt: Math.sqrt, abs: Math.abs, floor: Math.floor, ceil: Math.ceil,
    round: Math.round, sin: Math.sin, cos: Math.cos, tan: Math.tan,
    asin: Math.asin, acos: Math.acos, atan: Math.atan, exp: Math.exp,
    ln: Math.log, log: function (x) { return Math.log10(x) },
    log2: function (x) { return Math.log2(x) }
}
var CONSTS = { pi: Math.PI, e: Math.E, tau: 2 * Math.PI }

function tokens(src) {
    var out = [], i = 0
    while (i < src.length) {
        var c = src.charAt(i)
        if (/\s/.test(c)) { i++; continue }
        var m = /^(0x[0-9a-f]+|0b[01]+|0o[0-7]+|\d+(\.\d*)?(e[+-]?\d+)?|\.\d+)/i.exec(src.substring(i))
        if (m) {
            var t = m[0].toLowerCase(), v
            if (t.indexOf("0x") === 0) v = parseInt(t.substring(2), 16)
            else if (t.indexOf("0b") === 0) v = parseInt(t.substring(2), 2)
            else if (t.indexOf("0o") === 0) v = parseInt(t.substring(2), 8)
            else v = parseFloat(t)
            out.push({ k: "n", v: v })
            i += m[0].length
            continue
        }
        m = /^[a-z][a-z0-9]*/i.exec(src.substring(i))
        if (m) { out.push({ k: "id", v: m[0].toLowerCase() }); i += m[0].length; continue }
        if ("+-*/%^()".indexOf(c) >= 0) { out.push({ k: c }); i++; continue }
        if (c === "×") { out.push({ k: "*" }); i++; continue }
        if (c === "÷") { out.push({ k: "/" }); i++; continue }
        throw new Error("unexpected " + c)
    }
    return out
}

function evaluate(src) {
    var ts = tokens(src), p = 0
    function peek() { return ts[p] ? ts[p].k : "" }
    function eat(k) { if (peek() !== k) throw new Error("expected " + k); return ts[p++] }
    function expr() {
        var v = term()
        while (peek() === "+" || peek() === "-") v = ts[p++].k === "+" ? v + term() : v - term()
        return v
    }
    function term() {
        var v = power()
        while (peek() === "*" || peek() === "/" || peek() === "%") {
            var op = ts[p++].k, r = power()
            v = op === "*" ? v * r : op === "/" ? v / r : v % r
        }
        return v
    }
    function power() {
        var b = unary()
        if (peek() === "^") { p++; return Math.pow(b, power()) }
        return b
    }
    function unary() {
        if (peek() === "-") { p++; return -unary() }
        if (peek() === "+") { p++; return unary() }
        return call()
    }
    function call() {
        if (peek() === "id") {
            var name = ts[p++].v
            if (FUNCS[name] && peek() === "(") {
                p++
                var a = expr()
                eat(")")
                return FUNCS[name](a)
            }
            if (CONSTS[name] !== undefined) return CONSTS[name]
            throw new Error("unknown " + name)
        }
        if (peek() === "(") { p++; var v = expr(); eat(")"); return v }
        if (peek() === "n") return ts[p++].v
        throw new Error("incomplete")
    }
    if (!ts.length) throw new Error("empty")
    var v = expr()
    if (p < ts.length) throw new Error("trailing input")
    if (!isFinite(v)) throw new Error("not a number")
    return v
}

// The result, and for whole numbers its hex and binary too.
function answer(src) {
    try {
        var v = evaluate(src)
        var text = Math.abs(v) >= 1e15 || (Math.abs(v) < 1e-6 && v !== 0)
            ? v.toExponential(6) : String(Math.round(v * 1e10) / 1e10)
        var extra = ""
        if (Number.isInteger(v) && Math.abs(v) < 4294967296 && v >= 0)
            extra = "0x" + v.toString(16).toUpperCase() + "   0b" + v.toString(2)
        return { ok: true, text: text, extra: extra }
    } catch (e) {
        return { ok: false, text: "", extra: e.message }
    }
}
