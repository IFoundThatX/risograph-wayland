.pragma library

// Fuzzy matching for the panels. A contiguous match beats a scattered one, a
// match at the start of a word beats one inside it, and earlier beats later.
// -1 means no match.

function boundary(t, i) {
    return i === 0 || " -_./:([".indexOf(t.charAt(i - 1)) >= 0
}

function score(query, text) {
    if (!query) return 0
    var q = query.toLowerCase()
    var t = String(text || "").toLowerCase()
    if (!t) return -1
    var at = t.indexOf(q)
    if (at >= 0) {
        var s = 1000 - at * 3 - (t.length - q.length) * 0.2
        if (at === 0) s += 400
        else if (boundary(t, at)) s += 200
        return s
    }
    // a subsequence: every query character, in order
    var total = 0, from = 0, last = -2, run = 0
    for (var i = 0; i < q.length; i++) {
        var c = q.charAt(i)
        if (c === " ") continue
        var found = t.indexOf(c, from)
        if (found < 0) return -1
        if (found === last + 1) { run++; total += 8 * run } else run = 0
        if (boundary(t, found)) total += 14
        total += 2 - Math.min(12, found - from) * 0.6
        last = found
        from = found + 1
    }
    return total
}

// The best score over several fields; later fields count for less.
function best(query, fields) {
    var top = -1
    for (var i = 0; i < fields.length; i++) {
        var s = score(query, fields[i])
        if (s < 0) continue
        s = s * (i === 0 ? 1 : 0.7)
        if (s > top) top = s
    }
    return top
}

// Filter and rank rows by query. `key(row)` gives the fields to search.
function rank(rows, query, key) {
    if (!query) return rows
    var out = []
    for (var i = 0; i < rows.length; i++) {
        var s = best(query, key(rows[i]))
        if (s >= 0) out.push({ row: rows[i], s: s, i: i })
    }
    out.sort(function (a, b) { return b.s - a.s || a.i - b.i })
    return out.map(function (x) { return x.row })
}
