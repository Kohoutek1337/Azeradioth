//! Self-update logic that doesn't depend on the OS: versions, the release list, checksums.

pub const REPO: &str = "Kohoutek1337/Azeradioth";
pub const ASSET: &str = "AzeradiothHelper.exe";

/// "0.5.1" -> 5001 (major, minor, patch, each up to 999).
pub fn version_num(v: &str) -> u32 {
    let mut n = 0;
    for p in v.trim().trim_start_matches('v').split('.').take(3) {
        n = n * 1000 + p.chars().take_while(|c| c.is_ascii_digit()).collect::<String>().parse::<u32>().unwrap_or(0);
    }
    n
}

/// The newest version in GitHub's release list (JSON), drafts excluded.
pub fn newest_release(json: &str) -> Option<String> {
    let mut best: Option<String> = None;
    // each release object has "tag_name":"vX.Y.Z" and "draft":bool; split on tag names
    for part in json.split("\"tag_name\"").skip(1) {
        let rest = part.trim_start().trim_start_matches(':').trim_start();
        let Some(rest) = rest.strip_prefix('"') else { continue };
        let Some(end) = rest.find('"') else { continue };
        let tag = &rest[..end];
        let obj_end = part.find("\"tag_name\"").unwrap_or(part.len());
        if part[..obj_end].contains("\"draft\":true") || part[..obj_end].contains("\"draft\": true") {
            continue;
        }
        let v = tag.trim_start_matches('v').to_string();
        if version_num(&v) > 0 && best.as_ref().map(|b| version_num(&v) > version_num(b)).unwrap_or(true) {
            best = Some(v);
        }
    }
    best
}

/// The SHA-256 of `name` in a SHA256SUMS.txt ("<hex>  <name>" per line).
pub fn checksum_for(sums: &str, name: &str) -> Option<[u8; 32]> {
    for line in sums.lines() {
        let mut it = line.split_whitespace();
        let (Some(hex), Some(file)) = (it.next(), it.next()) else { continue };
        if file.trim_start_matches('*') != name || hex.len() != 64 {
            continue;
        }
        let mut out = [0u8; 32];
        for i in 0..32 {
            out[i] = u8::from_str_radix(&hex[2 * i..2 * i + 2], 16).ok()?;
        }
        return Some(out);
    }
    None
}

/// SHA-256 (FIPS 180-4).
pub fn sha256(data: &[u8]) -> [u8; 32] {
    const K: [u32; 64] = [
        0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5, 0xd807aa98,
        0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174, 0xe49b69c1, 0xefbe4786,
        0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da, 0x983e5152, 0xa831c66d, 0xb00327c8,
        0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967, 0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13,
        0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85, 0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819,
        0xd6990624, 0xf40e3585, 0x106aa070, 0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a,
        0x5b9cca4f, 0x682e6ff3, 0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7,
        0xc67178f2,
    ];
    let mut h: [u32; 8] =
        [0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, 0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19];
    let mut msg = data.to_vec();
    let bits = (data.len() as u64).wrapping_mul(8);
    msg.push(0x80);
    while msg.len() % 64 != 56 {
        msg.push(0);
    }
    msg.extend_from_slice(&bits.to_be_bytes());
    for block in msg.chunks(64) {
        let mut w = [0u32; 64];
        for i in 0..16 {
            w[i] = u32::from_be_bytes([block[4 * i], block[4 * i + 1], block[4 * i + 2], block[4 * i + 3]]);
        }
        for i in 16..64 {
            let s0 = w[i - 15].rotate_right(7) ^ w[i - 15].rotate_right(18) ^ (w[i - 15] >> 3);
            let s1 = w[i - 2].rotate_right(17) ^ w[i - 2].rotate_right(19) ^ (w[i - 2] >> 10);
            w[i] = w[i - 16].wrapping_add(s0).wrapping_add(w[i - 7]).wrapping_add(s1);
        }
        let [mut a, mut b, mut c, mut d, mut e, mut f, mut g, mut hh] = h;
        for i in 0..64 {
            let s1 = e.rotate_right(6) ^ e.rotate_right(11) ^ e.rotate_right(25);
            let ch = (e & f) ^ (!e & g);
            let t1 = hh.wrapping_add(s1).wrapping_add(ch).wrapping_add(K[i]).wrapping_add(w[i]);
            let s0 = a.rotate_right(2) ^ a.rotate_right(13) ^ a.rotate_right(22);
            let maj = (a & b) ^ (a & c) ^ (b & c);
            let t2 = s0.wrapping_add(maj);
            hh = g;
            g = f;
            f = e;
            e = d.wrapping_add(t1);
            d = c;
            c = b;
            b = a;
            a = t1.wrapping_add(t2);
        }
        for (x, y) in h.iter_mut().zip([a, b, c, d, e, f, g, hh]) {
            *x = x.wrapping_add(y);
        }
    }
    let mut out = [0u8; 32];
    for (i, v) in h.iter().enumerate() {
        out[4 * i..4 * i + 4].copy_from_slice(&v.to_be_bytes());
    }
    out
}

#[cfg(test)]
mod tests {
    use super::*;

    fn hex(b: &[u8]) -> String {
        b.iter().map(|x| format!("{:02x}", x)).collect()
    }

    #[test]
    fn sha() {
        assert_eq!(hex(&sha256(b"")), "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855");
        assert_eq!(hex(&sha256(b"abc")), "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad");
        let long = vec![b'a'; 1_000_00];
        assert_eq!(hex(&sha256(&long)).len(), 64);
        assert_eq!(
            hex(&sha256(b"abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq")),
            "248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1"
        );
    }

    #[test]
    fn releases() {
        let json = r#"[{"url":"x","tag_name":"v0.5.1","draft":false,"prerelease":true},
            {"tag_name":"v0.6.0","draft":true},{"tag_name": "v0.10.0", "draft": false},{"tag_name":"v0.4.0","draft":false}]"#;
        assert_eq!(newest_release(json).as_deref(), Some("0.10.0"));
        assert!(version_num("0.10.0") > version_num("0.9.9"));
        assert_eq!(newest_release("[]"), None);
        let sums = "aa  other.zip\nba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad  AzeradiothHelper.exe\n";
        assert_eq!(checksum_for(sums, ASSET), Some(sha256(b"abc")));
        assert_eq!(checksum_for(sums, "nope.exe"), None);
    }
}
