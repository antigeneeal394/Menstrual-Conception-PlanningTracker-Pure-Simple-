/**
 * 纯 ArkTS 实现的加盐 SHA-256 隐私锁哈希工具
 * 无第三方依赖，本地离线校验隐私锁 PIN，不在明文中保存密码。
 */

const SHA256_K: number[] = [
  0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
  0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
  0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
  0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
  0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
  0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
  0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
  0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2
];

export class PrivacyHash {
  static generateSalt(): string {
    const chars: string = '0123456789abcdef';
    let out: string = '';
    const seedTime: number = Date.now();
    for (let i = 0; i < 16; i++) {
      const idx: number = Math.floor(Math.random() * 16 + ((seedTime >> (i % 8)) & 0x0f)) % 16;
      out += chars.charAt(idx);
    }
    return out;
  }

  static hashPin(pin: string, salt: string): string {
    // 迭代拉伸 1000 次以提升离线 PIN 防暴力破解强度
    let digest: string = PrivacyHash.sha256Hex(`puremoon:${salt}:${pin}`);
    for (let i = 0; i < 1000; i++) {
      digest = PrivacyHash.sha256Hex(`${digest}:${salt}:${i}`);
    }
    return digest;
  }

  static verifyPin(pin: string, salt: string, expectedHash: string): boolean {
    if (pin.length < 4 || expectedHash.length === 0) {
      return false;
    }
    const candidate: string = PrivacyHash.hashPin(pin, salt);
    if (candidate.length !== expectedHash.length) {
      return false;
    }
    let diff: number = 0;
    for (let i = 0; i < candidate.length; i++) {
      diff |= candidate.charCodeAt(i) ^ expectedHash.charCodeAt(i);
    }
    return diff === 0;
  }

  static sha256Hex(message: string): string {
    const bytes: number[] = PrivacyHash.utf8Bytes(message);
    const bitLen: number = bytes.length * 8;

    bytes.push(0x80);
    while ((bytes.length % 64) !== 56) {
      bytes.push(0x00);
    }

    const highBits: number = Math.floor(bitLen / 0x100000000);
    const lowBits: number = bitLen >>> 0;
    bytes.push((highBits >>> 24) & 0xff);
    bytes.push((highBits >>> 16) & 0xff);
    bytes.push((highBits >>> 8) & 0xff);
    bytes.push(highBits & 0xff);
    bytes.push((lowBits >>> 24) & 0xff);
    bytes.push((lowBits >>> 16) & 0xff);
    bytes.push((lowBits >>> 8) & 0xff);
    bytes.push(lowBits & 0xff);

    let h0: number = 0x6a09e667;
    let h1: number = 0xbb67ae85;
    let h2: number = 0x3c6ef372;
    let h3: number = 0xa54ff53a;
    let h4: number = 0x510e527f;
    let h5: number = 0x9b05688c;
    let h6: number = 0x1f83d9ab;
    let h7: number = 0x5be0cd19;

    const w: number[] = [];
    for (let i = 0; i < 64; i++) {
      w.push(0);
    }

    for (let chunk = 0; chunk < bytes.length; chunk += 64) {
      for (let i = 0; i < 16; i++) {
        const j: number = chunk + i * 4;
        w[i] = ((bytes[j] << 24) | (bytes[j + 1] << 16) | (bytes[j + 2] << 8) | bytes[j + 3]) >>> 0;
      }
      for (let i = 16; i < 64; i++) {
        const s0: number = PrivacyHash.rotr(w[i - 15], 7) ^ PrivacyHash.rotr(w[i - 15], 18) ^ (w[i - 15] >>> 3);
        const s1: number = PrivacyHash.rotr(w[i - 2], 17) ^ PrivacyHash.rotr(w[i - 2], 19) ^ (w[i - 2] >>> 10);
        w[i] = (w[i - 16] + s0 + w[i - 7] + s1) >>> 0;
      }

      let a: number = h0;
      let b: number = h1;
      let c: number = h2;
      let d: number = h3;
      let e: number = h4;
      let f: number = h5;
      let g: number = h6;
      let h: number = h7;

      for (let i = 0; i < 64; i++) {
        const S1: number = PrivacyHash.rotr(e, 6) ^ PrivacyHash.rotr(e, 11) ^ PrivacyHash.rotr(e, 25);
        const ch: number = (e & f) ^ ((~e) & g);
        const temp1: number = (h + S1 + ch + SHA256_K[i] + w[i]) >>> 0;
        const S0: number = PrivacyHash.rotr(a, 2) ^ PrivacyHash.rotr(a, 13) ^ PrivacyHash.rotr(a, 22);
        const maj: number = (a & b) ^ (a & c) ^ (b & c);
        const temp2: number = (S0 + maj) >>> 0;

        h = g;
        g = f;
        f = e;
        e = (d + temp1) >>> 0;
        d = c;
        c = b;
        b = a;
        a = (temp1 + temp2) >>> 0;
      }

      h0 = (h0 + a) >>> 0;
      h1 = (h1 + b) >>> 0;
      h2 = (h2 + c) >>> 0;
      h3 = (h3 + d) >>> 0;
      h4 = (h4 + e) >>> 0;
      h5 = (h5 + f) >>> 0;
      h6 = (h6 + g) >>> 0;
      h7 = (h7 + h) >>> 0;
    }

    return PrivacyHash.toHex32(h0) +
      PrivacyHash.toHex32(h1) +
      PrivacyHash.toHex32(h2) +
      PrivacyHash.toHex32(h3) +
      PrivacyHash.toHex32(h4) +
      PrivacyHash.toHex32(h5) +
      PrivacyHash.toHex32(h6) +
      PrivacyHash.toHex32(h7);
  }

  private static rotr(x: number, n: number): number {
    return ((x >>> n) | (x << (32 - n))) >>> 0;
  }

  private static toHex32(n: number): string {
    const hex: string = (n >>> 0).toString(16);
    let pad: string = '';
    for (let i = hex.length; i < 8; i++) {
      pad += '0';
    }
    return pad + hex;
  }

  private static utf8Bytes(str: string): number[] {
    const out: number[] = [];
    for (let i = 0; i < str.length; i++) {
      const code: number = str.charCodeAt(i);
      if (code < 0x80) {
        out.push(code);
      } else if (code < 0x800) {
        out.push(0xc0 | (code >> 6));
        out.push(0x80 | (code & 0x3f));
      } else if (code >= 0xd800 && code <= 0xdbff) {
        if (i + 1 < str.length) {
          const low: number = str.charCodeAt(i + 1);
          if (low >= 0xdc00 && low <= 0xdfff) {
            const cp: number = 0x10000 + ((code - 0xd800) << 10) + (low - 0xdc00);
            out.push(0xf0 | (cp >> 18));
            out.push(0x80 | ((cp >> 12) & 0x3f));
            out.push(0x80 | ((cp >> 6) & 0x3f));
            out.push(0x80 | (cp & 0x3f));
            i++;
          } else {
            out.push(0xef, 0xbf, 0xbd);
          }
        } else {
          out.push(0xef, 0xbf, 0xbd);
        }
      } else if (code >= 0xdc00 && code <= 0xdfff) {
        out.push(0xef, 0xbf, 0xbd);
      } else {
        out.push(0xe0 | (code >> 12));
        out.push(0x80 | ((code >> 6) & 0x3f));
        out.push(0x80 | (code & 0x3f));
      }
    }
    return out;
  }
}
