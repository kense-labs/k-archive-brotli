namespace prefix;
import std;
struct Bits { pos: i64 = 0, bad: bool = false }
struct Code { counts: i64[16] = [0; 16], items: i64[704] = [0; 704], single: i64 = -1 }
fn read(s: const u8[:], r: Bits&, n: i64) -> i64 {
    if n > s.len * 8 - r.pos || r.bad { r.bad = true; return 0; }
    var v = 0; for j in n { v |= (((s[r.pos >> 3] as i64) >> (r.pos & 7)) & 1) << j; r.pos += 1; } return v;
}
fn count(s: const u8[:], r: Bits&) -> i64 {
    if read(s, r, 1) == 0 { return 1; } let n = read(s, r, 3); return 1 + (1 << n) + read(s, r, n);
}
fn symbol(s: const u8[:], r: Bits&, t: const Code&) -> i64 {
    if t.single >= 0 { return t.single; }
    var first = 0; var offset = 0; var code = 0;
    for length in 1..16 {
        code = 2 * code + read(s, r, 1); if r.bad { break; } let n = t.counts[length];
        if code < first + n { return t.items[offset + code - first]; }
        offset += n; first = 2 * (first + n);
    }
    r.bad = true; return 0;
}
fn build(widths: const i64[:], t: Code&) -> bool {
    var count = 0; var only = 0;
    for w, i in widths { if w != 0 { count += 1; only = i; t.counts[w] += 1; } }
    if count == 1 { t.single = only; return true; }
    var pos: i64[16] = [0; 16]; var free = 1;
    for i in 1..16 { pos[i] = pos[i - 1] + t.counts[i - 1]; free = 2 * free - t.counts[i]; if free < 0 { return false; } }
    if free != 0 { return false; }
    for w, i in widths { if w != 0 { t.items[pos[w]] = i; pos[w] += 1; } }
    return true;
}
fn parse(s: const u8[:], r: Bits&, alphabet: i64, t: Code&) -> bool {
    if alphabet < 1 || alphabet > 704 { return false; }
    var widths: i64[704] = [0; 704]; let skip = read(s, r, 2);
    if skip == 1 {
        let n = 1 + read(s, r, 2); var bits = 0; while (1 << bits) < alphabet { bits += 1; }
        var ids: i64[4] = [0; 4];
        for i in n { let v = read(s, r, bits); if v >= alphabet || widths[v] != 0 { return false; } ids[i] = v; widths[v] = 1; }
        if n == 3 { widths[ids[1]] = 2; widths[ids[2]] = 2; }
        if n == 4 {
            if read(s, r, 1) == 0 { for i in 4 { widths[ids[i]] = 2; } }
            else { widths[ids[1]] = 2; widths[ids[2]] = 3; widths[ids[3]] = 3; }
        }
    } else {
        let order = [1, 2, 3, 4, 0, 5, 17, 6, 16, 7, 8, 9, 10, 11, 12, 13, 14, 15];
        var lens: i64[18] = [0; 18]; var space = 32;
        for i in skip..18 {
            let x = read(s, r, 2); var v = if x == 0 { 0 } else if x == 1 { 4 } else { 3 };
            if x == 3 { v = if read(s, r, 1) == 0 { 2 } else if read(s, r, 1) == 0 { 1 } else { 5 }; }
            lens[order[i]] = v; if v != 0 { space -= 32 >> v; } if space <= 0 { break; }
        }
        var code = Code { .. }; if !build(lens, code) { return false; }
        var prev = 8; var run = 0; var last = -1; var p = 0; space = 32768;
        while space > 0 && p < alphabet && !r.bad {
            let sym = symbol(s, r, code); var n = 1; var w = sym;
            if sym < 16 { run = 0; if w != 0 { prev = w; } }
            else {
                let bits = sym - 14; w = if sym == 16 { prev } else { 0 };
                if last != sym { run = 0; } let old = run; if run > 0 { run = (run - 2) << bits; }
                run += 3 + read(s, r, bits); n = run - old;
            }
            last = sym; if n > alphabet - p { return false; }
            if w != 0 { space -= n * (32768 >> w); }
            for i in n { widths[p] = w; p += 1; }
        }
        if space != 0 { return false; }
    }
    return !r.bad && build(widths[0..alphabet], t);
}
fn context_map(s: const u8[:], r: Bits&, size: i64, map: i64[>..]&) -> i64 {
    let trees = count(s, r); if trees == 1 { for i in size { map.push(0); } return 1; }
    var max_run = 0; if read(s, r, 1) == 1 { max_run = 1 + read(s, r, 4); }
    var code = Code { .. }; if !parse(s, r, trees + max_run, code) { return 0; }
    while map.len < size && !r.bad {
        let sym = symbol(s, r, code);
        if sym == 0 { map.push(0); } else if sym <= max_run {
            let n = (1 << sym) + read(s, r, sym); if n > size - map.len { return 0; } for i in n { map.push(0); }
        } else { map.push(sym - max_run); }
    }
    if read(s, r, 1) == 1 {
        var list: i64[256] = [0; 256]; for i in trees { list[i] = i; }
        for i in size { var j = map[i]; let v = list[j]; while j > 0 { list[j] = list[j - 1]; j -= 1; } list[0] = v; map[i] = v; }
    }
    var seen: bool[256] = [false; 256]; for v in map { seen[v] = true; }
    for i in trees { if !seen[i] { return 0; } } return if r.bad { 0 } else { trees };
}
struct Switch { types: i64 = 1, left: i64 = 0, prev: i64 = 1, current: i64 = 0, kind: Code = Code { .. }, length: Code = Code { .. } }
fn run(s: const u8[:], r: Bits&, t: const Code&) -> i64 {
    let sizes = [1, 5, 9, 13, 17, 25, 33, 41, 49, 65, 81, 97, 113, 145, 177, 209, 241, 305, 369, 497, 753, 1265, 2289, 4337, 8433, 16625];
    let extra = [2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 6, 6, 7, 8, 9, 10, 11, 12, 13, 24];
    let code = symbol(s, r, t); return sizes[code] + read(s, r, extra[code]);
}
fn setup(s: const u8[:], r: Bits&, b: Switch&) -> bool {
    b.types = count(s, r); if b.types == 1 { return !r.bad; }
    if !parse(s, r, b.types + 2, b.kind) || !parse(s, r, 26, b.length) { return false; }
    b.left = run(s, r, b.length); return !r.bad;
}
fn next(s: const u8[:], r: Bits&, b: Switch&) -> i64 {
    if b.types == 1 { return 0; }
    if b.left == 0 {
        let code = symbol(s, r, b.kind); let v = if code == 0 { b.prev } else if code == 1 { (b.current + 1) % b.types } else { code - 2 };
        b.prev = b.current; b.current = v; b.left = run(s, r, b.length);
    }
    b.left -= 1; return b.current;
}
