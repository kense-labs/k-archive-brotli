namespace archive_brotli;
import std;
import .internal.tables;
import .internal.prefix;
struct Meta { start_bit: i64, stop_bit: i64, first: i64, after: i64, kind: i64, window: i64 }
struct History { dist: i64[4] = [4, 11, 15, 16] }
inline fn brotli_diagnostic(rc: i64) -> const u8[:] { if rc == 0 { return "ok"; } if rc == 1 { return "invalid header or padding"; } if rc == 2 { return "output limit"; } if rc == 3 { return "invalid prefix code or context map"; } if rc == 4 { return "invalid command"; } if rc == 5 { return "invalid dictionary reference"; } if rc == 6 { return "truncated stream"; } if rc == 7 { return "trailing data"; } if rc == 8 { return "meta-block limit"; } return "unsafe path"; }
fn window_bits(s: const u8[:], r: prefix::Bits&) -> i64 {
    if prefix::read(s, r, 1) == 0 { return 16; } let n = prefix::read(s, r, 3); if n != 0 { return 17 + n; }
    let m = prefix::read(s, r, 3); if m == 1 { return 0; } return if m == 0 { 17 } else { 8 + m };
}
fn align(s: const u8[:], r: prefix::Bits&) -> bool { return prefix::read(s, r, (8 - (r.pos & 7)) & 7) == 0 && !r.bad; }
fn dictionary(id: i64, n: i64, remaining: i64, out: u8[>..]&) -> bool {
    if n < 4 || n > 24 { return false; } let data = tables::words(n); let count = data.len / n;
    let op = id / count; if op >= 121 { return false; }
    let tab = tables::ops(); let tokens = tables::affix(); let pre = tab[3 * op] as i64; let post = tab[3 * op + 2] as i64;
    let kind = tab[3 * op + 1] as i64; let len1 = tokens[pre] as i64; let len2 = tokens[post] as i64;
    var first = (id % count) * n; var stop = first + n;
    if kind >= 12 { first += min(n, kind - 11); } else if kind <= 9 { stop -= min(n, kind); }
    if len1 + len2 + stop - first > remaining { return false; }
    out.append(tokens[pre + 1..pre + 1 + len1]); var j = out.len; out.append(data[first..stop]);
    if kind == 10 || kind == 11 {
        while j < out.len {
            let c = out[j];
            if c < 192 { if c >= 97 && c <= 122 { out[j] ^= 32; } j += 1; }
            else if c < 224 { if j + 1 < out.len { out[j + 1] ^= 32; } j += 2; }
            else { if j + 2 < out.len { out[j + 2] ^= 5; } j += 3; }
            if kind == 10 { break; }
        }
    }
    out.append(tokens[post + 1..post + 1 + len2]); return true;
}
fn insertion(s: const u8[:], r: prefix::Bits&, cmd: i64) -> i64 {
    let group = [0, 0, 0, 0, 8, 8, 0, 16, 8, 16, 16];
    let base = [0, 1, 2, 3, 4, 5, 6, 8, 10, 14, 18, 26, 34, 50, 66, 98, 130, 194, 322, 578, 1090, 2114, 6210, 22594];
    let bits = [0, 0, 0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 7, 8, 9, 10, 12, 14, 24];
    let i = group[cmd >> 6] + ((cmd >> 3) & 7); return base[i] + prefix::read(s, r, bits[i]);
}
fn copy_len(s: const u8[:], r: prefix::Bits&, cmd: i64) -> i64 {
    let group = [0, 8, 0, 8, 0, 8, 16, 0, 16, 8, 16];
    let base = [2, 3, 4, 5, 6, 7, 8, 9, 10, 12, 14, 18, 22, 30, 38, 54, 70, 102, 134, 198, 326, 582, 1094, 2118];
    let bits = [0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 7, 8, 9, 10, 24];
    let i = group[cmd >> 6] + (cmd & 7); return base[i] + prefix::read(s, r, bits[i]);
}
fn distance(s: const u8[:], r: prefix::Bits&, h: const History&, code: i64, direct: i64, post: i64) -> i64 {
    if code < 4 { return h.dist[code]; }
    if code < 16 { let delta = [-1, 1, -2, 2, -3, 3]; return h.dist[(code - 4) / 6] + delta[(code - 4) % 6]; }
    if code < 16 + direct { return code - 15; }
    let v = code - 16 - direct; let high = v >> post; let low = v & ((1 << post) - 1); let n = 1 + (high >> 1);
    let offset = ((2 + (high & 1)) << n) - 4; return ((offset + prefix::read(s, r, n)) << post) + low + direct + 1;
}
fn literal_context(out: const u8[:], mode: i64) -> i64 {
    let last = if out.len > 0 { out[out.len - 1] as i64 } else { 0 }; let prev = if out.len > 1 { out[out.len - 2] as i64 } else { 0 };
    let context = tables::context(); return context[mode * 512 + last] | context[mode * 512 + 256 + prev];
}
fn codes(s: const u8[:], r: prefix::Bits&, count: i64, alphabet: i64, trees: prefix::Code[>..]&) -> bool {
    for i in count { var t = prefix::Code { .. }; if !prefix::parse(s, r, alphabet, t) { return false; } trees.push(t); } return true;
}
fn compressed(s: const u8[:], r: prefix::Bits&, h: History&, window: i64, goal: i64, out: u8[>..]&) -> i64 {
    var lit = prefix::Switch { .. }; var cmd = prefix::Switch { .. }; var dist = prefix::Switch { .. };
    if !prefix::setup(s, r, lit) || !prefix::setup(s, r, cmd) || !prefix::setup(s, r, dist) { return 3; }
    let post = prefix::read(s, r, 2); let direct = prefix::read(s, r, 4) << post;
    var modes: i64[256] = [0; 256]; for i in lit.types { modes[i] = prefix::read(s, r, 2); }
    var lm:    i64[>..] = []; var dm: i64[>..] = [];
    let nl = prefix::context_map(s, r, lit.types * 64, lm); if nl == 0 { return 3; }
    let nd = prefix::context_map(s, r, dist.types * 4, dm); if nd == 0 { return 3; }
    var trees: prefix::Code[>..] = [];
    if !codes(s, r, nl, 256, trees) || !codes(s, r, cmd.types, 704, trees) || !codes(s, r, nd, 16 + direct + (48 << post), trees) { return 3; }
    while out.len < goal {
        let before = out.len; let bit = r.pos; let index = prefix::next(s, r, cmd);
        let code = prefix::symbol(s, r, trees[nl + index]);
        let add = insertion(s, r, code); let length = copy_len(s, r, code);
        if r.bad || add > goal - out.len { return 4; }
        for i in add {
            let kind = prefix::next(s, r, lit); let ctx = literal_context(out, modes[kind]); let v = prefix::symbol(s, r, trees[lm[64 * kind + ctx]]);
            if r.bad { return 6; } out.push(v as u8);
        }
        if out.len == goal { break; }
        var dc = 0;
        if code >= 128 {
            let kind = prefix::next(s, r, dist); let ctx = min(length - 2, 3); dc = prefix::symbol(s, r, trees[nl + cmd.types + dm[4 * kind + ctx]]);
        }
        let back = distance(s, r, h, dc, direct, post); if r.bad || back < 1 { return 4; }
        let max_dist = min(window, out.len);
        if back > max_dist {
            if !dictionary(back - max_dist - 1, length, goal - out.len, out) { return 5; }
        } else {
            if length > goal - out.len { return 4; }
            if dc != 0 { h.dist[3] = h.dist[2]; h.dist[2] = h.dist[1]; h.dist[1] = h.dist[0]; h.dist[0] = back; }
            for i in length { let c = out[out.len - back]; out.push(c); }
        }
        if bit == r.pos && before == out.len { return 4; }
    }
    return 0;
}
fn body(s: const u8[:], limit: i64, max_blocks: i64, base: i64, buf: u8[>..]&, blocks: Meta[>..]&, r: prefix::Bits&) -> i64 {
    let bits = window_bits(s, r); if bits == 0 || r.bad { return 1; } let window = (1 << bits) - 16; var history = History { .. };
    loop {
        let begin = r.pos; let last = prefix::read(s, r, 1) != 0; if last && prefix::read(s, r, 1) != 0 { break; }
        if r.bad { return 6; } if blocks.len >= max_blocks { return 8; }
        let first = buf.len; let n = prefix::read(s, r, 2) + 4; var kind = 0;
        if n == 7 {
            kind = 2; if prefix::read(s, r, 1) != 0 { return 1; } let bytes = prefix::read(s, r, 2); var skip = 0;
            if bytes > 0 { skip = prefix::read(s, r, 8 * bytes); if bytes > 1 && skip < (1 << (8 * bytes - 8)) { return 1; } skip += 1; }
            if !align(s, r) || skip > s.len - r.pos / 8 { return 1; } r.pos += skip * 8;
        } else {
            let size = prefix::read(s, r, 4 * n) + 1; if n > 4 && size <= (1 << (4 * n - 4)) { return 1; }
            if r.bad { return 6; } if size > limit - buf.len { return 2; }
            if !last && prefix::read(s, r, 1) == 1 {
                kind = 1; if !align(s, r) { return 1; } let p = r.pos / 8; if size > s.len - p { return 6; } buf.append(s[p..p + size]); r.pos += size * 8;
            } else {
                let rc = compressed(s, r, history, window, buf.len + size, buf); if rc != 0 { return rc; }
            }
        }
        blocks.push(Meta { start_bit: begin, stop_bit: r.pos, first: base + first, after: base + buf.len, kind: kind, window: window }); if last { break; }
    }
    if !align(s, r) { return 1; } if r.pos != s.len * 8 { return 7; } return 0;
}
fn decode_body(s: const u8[:], limit: i64, max_blocks: i64, out: u8[>..]&, blocks: Meta[>..]&, bit: i64&) -> i64 {
    bit = 0; if limit < 0 { return 2; } var buf = str(""); var pending: Meta[>..] = []; var r = prefix::Bits { .. };
    let rc = body(s, limit, max_blocks, out.len, buf, pending, r); bit = r.pos; if rc != 0 { return rc; }
    out.append(buf); blocks.append(pending); return 0;
}
fn decode_named(name: const u8[:], s: const u8[:], limit: i64, max_blocks: i64, out: u8[>..]&, blocks: Meta[>..]&, bit: i64&) -> i64 {
    bit = 0;
    let n = name.len;
    if n == 0 || name[0] == '/' || name[n - 1] == '/' { return 9; }
    var slen = 0; var dots = 0;
    for i in n {
        let c = name[i];
        if c == 0 || c == 92 || c == 58 { return 9; }
        if c == '/' {
            if slen == 0 || (dots == slen && slen <= 2) { return 9; }
            slen = 0; dots = 0;
        } else {
            slen += 1; if c == '.' { dots += 1; }
        }
    }
    if dots == slen && slen <= 2 { return 9; }
    return decode_body(s, limit, max_blocks, out, blocks, bit);
}

fn decompress(s: const u8[:], limit: i64, out: u8[>..]&) -> i64 {
    var blocks: Meta[>..] = [];
    var bit = 0;
    return decode_body(s, limit, 1024, out, blocks, bit);
}

struct BitOut { bits: i64 = 0, n: i64 = 0 }
inline fn bo_put(dst: u8[>..]&, w: BitOut&, val: i64, width: i64) {
    w.bits |= val << w.n; w.n += width;
    while w.n >= 8 { dst.push((w.bits & 255) as u8); w.bits >>= 8; w.n -= 8; }
}
inline fn bo_align(dst: u8[>..]&, w: BitOut&) {
    if w.n > 0 { dst.push((w.bits & 255) as u8); w.bits = 0; w.n = 0; }
}

fn compress_uncompressed(data: const u8[:], out: u8[>..]&) -> i64 {
    out.clear();
    var w = BitOut { .. };
    // WBITS = 16 -> single 0 bit
    bo_put(out, w, 0, 1);
    var pos = 0;
    let n = data.len;
    while pos < n {
        var chunk = n - pos;
        if chunk > 65536 { chunk = 65536; }
        bo_put(out, w, 0, 1); // ISLAST = 0
        bo_put(out, w, 0, 2); // MNIBBLES = 4 (0 -> 4 nibbles = 16 bits)
        bo_put(out, w, chunk - 1, 16); // MLEN - 1
        bo_put(out, w, 1, 1); // ISUNCOMPRESSED = 1
        bo_align(out, w);
        out.append(data[pos..pos + chunk]);
        pos += chunk;
    }
    // Final empty meta-block: ISLAST=1, ISLASTEMPTY=1
    bo_put(out, w, 3, 2);
    bo_align(out, w);
    return 0;
}
