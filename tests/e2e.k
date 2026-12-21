import std;
import archive_brotli from "..";
fn main() {
    // brotli -c -q 11 -w 17 on UTF-8 text and markup, then -q 1 -w 16 for linked blocks.
    let src = "\x81\xf8\x9a\x00\x62\xa4\xaa\xfd\x35\x08\xa3\x2d\xba\xd0\x81\x89\x1c\x38\xb4\x8c\x0f\x9e\xb8\xbc\x2b\x19\x0e\x88\x14\xdc\xaf\x22\x8c\xad\xfe\xdc\x0a\x00\x3e"; let large = "\x83\xff\x7f\x00\xa0\xc3\xc4\xc6\xc8\xc0\x01\x5c\xfc\x4a\x91\xea\x0e\x1b\x8c\x39\x6e\x50\xd8\x9d\xf6\x1e\x00\xfe\xff\x01\x80\x0e\x13\x1b\x23\x03\x07\x70\xf1\x2b\x45\xaa\x3b\x6c\x30\xe6\xb8\x41\x61\x77\xda\x7b\x00\xf8\xff\x07\x00\x3a\x4c\x6c\x8c\x0c\x1c\xc0\xc5\xaf\x14\xa9\xee\xb0\xc1\x98\xe3\x06\x85\xdd\x69\xef\x01\xe0\xff\x1f\x00\xe8\x30\xb1\x31\x32\x70\x00\x17\xbf\x52\xa4\xba\xc3\x06\x63\x8e\x1b\x14\x76\xa7\xbd\x07\x30"; let empty = "\x33";
    var want = str(""); for i in 80 { want.append("<title>International information about the world: 茶</title>\n"); }
    var out = str("!"); var blocks: archive_brotli::Meta[>..] = []; var bit = 0;
    assert(archive_brotli::decode_body(empty, 0, 1, out, blocks, bit) == 0 && out.len == 1);
    assert(archive_brotli::decode_named("dir/page", src, want.len, 8, out, blocks, bit) == 0 && out[1..] == want[..] && blocks[0].first == 1 && bit == 8 * src.len);
    let count = blocks.len;
    assert(archive_brotli::brotli_diagnostic(archive_brotli::decode_body(src, want.len - 1, 8, out, blocks, bit)) == "output limit");
    assert(archive_brotli::decode_body(src, want.len, 0, out, blocks, bit) == 8);
    assert(archive_brotli::decode_named("../page", src, want.len, 8, out, blocks, bit) == 9);
    for i in src.len { assert(archive_brotli::decode_body(src[0..i], want.len, 8, out, blocks, bit) != 0 && bit <= 8 * i); }
    assert(archive_brotli::decode_body("\x11", 100, 1, out, blocks, bit) == 1 && out.len == want.len + 1 && blocks.len == count);
    var other = str(""); var m: archive_brotli::Meta[>..] = [];
    assert(archive_brotli::decode_body(large, 262144, 40, other, m, bit) == 0 && other.len == 262144 && m.len >= 2);
    for j in other.len { assert(other[j] == "abcd"[j % 4]); }
    var again = str(""); assert(archive_brotli::decode_body(src, want.len, 8, again, m, bit) == 0 && again[..] == want[..]);
    // Brotli has no checksum. A bit flip may also produce a different valid stream.
    for i in src.len {
        for shift in 8 {
            var changed = str(src); changed[i] ^= (1 << shift) as u8;
            var data = str(""); var meta: archive_brotli::Meta[>..] = []; var used = 0;
            let status = archive_brotli::decode_body(changed, want.len, 8, data, meta, used);
            assert(used <= changed.len * 8 && data.len <= want.len);
            if status != 0 { assert(data.len == 0 && meta.len == 0); }
        }
    }
    // Exercise metadata + uncompressed block, block switching, and static dictionary n=23/24 and UTF-8 uppercase.
    var mu_out = str(""); var mu_m: archive_brotli::Meta[>..] = []; var mu_bit = 0;
    assert(archive_brotli::decode_body("\x2c\x00\x4d\x08\x00\x08\x68\x69\x03", 16, 8, mu_out, mu_m, mu_bit) == 0 && mu_out[..] == "hi" && mu_m.len == 2);
    var sw_out = str(""); var sw_m: archive_brotli::Meta[>..] = []; var sw_bit = 0;
    assert(archive_brotli::decode_body("\x22\x00\x20\xa2\x00\x00\x00\x11\x14\x10\x04\x00", 16, 8, sw_out, sw_m, sw_bit) == 0 && sw_out[..] == "AA");
    var dict_out = str("");
    assert(archive_brotli::dictionary(0, 23, 64, dict_out) && dict_out.len == 23);
    assert(archive_brotli::dictionary(0, 24, 64, dict_out) && dict_out.len == 47);
    assert(archive_brotli::dictionary(45995, 4, 64, dict_out));
    assert(archive_brotli::dictionary(45583, 4, 64, dict_out));
    // Test compress_uncompressed and decompress
    var cb = str(""); var db = str("");
    assert(archive_brotli::compress_uncompressed("hello brotli!", cb) == 0);
    assert(archive_brotli::decompress(cb, 64, db) == 0 && db[..] == "hello brotli!");
    var cb0 = str(""); var db0 = str("");
    assert(archive_brotli::compress_uncompressed("", cb0) == 0 && archive_brotli::decompress(cb0, 0, db0) == 0 && db0.len == 0);
    print("E2E OK");
}
