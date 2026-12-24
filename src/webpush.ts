export type PushSubscriptionData = {
  endpoint: string;
  keys: {
    p256dh: string;
    auth: string;
  };
};

export type VapidKeyPair = {
  publicKey: string;
  privateJwk: JsonWebKey;
};

export type PushNotificationPayload = {
  title: string;
  body: string;
  url: string;
  tag?: string;
  roomId?: string;
  force?: boolean;
};

export type WebPushSendResult = {
  ok: boolean;
  status: number;
  gone: boolean;
  error?: string;
};

const encoder = new TextEncoder();

export function base64UrlEncode(bytes: Uint8Array): string {
  let binary = '';
  for (let i = 0; i < bytes.length; i++) {
    binary += String.fromCharCode(bytes[i]);
  }
  return btoa(binary).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/g, '');
}

export function base64UrlDecode(input: string): Uint8Array<ArrayBuffer> {
  const padded = input.replace(/-/g, '+').replace(/_/g, '/') + '='.repeat((4 - (input.length % 4)) % 4);
  const binary = atob(padded);
  const buffer = new ArrayBuffer(binary.length);
  const out = new Uint8Array(buffer);
  for (let i = 0; i < binary.length; i++) {
    out[i] = binary.charCodeAt(i);
  }
  return out;
}

function concatBytes(...parts: Uint8Array[]): Uint8Array<ArrayBuffer> {
  const total = parts.reduce((sum, p) => sum + p.length, 0);
  const buffer = new ArrayBuffer(total);
  const out = new Uint8Array(buffer);
  let offset = 0;
  for (const part of parts) {
    out.set(part, offset);
    offset += part.length;
  }
  return out;
}

// Pure-BigInt P-256 (secp256r1) ECDH fallback for runtimes without SubtleCrypto ECDH.
const P256_P = 0xffffffff00000001000000000000000000000000ffffffffffffffffffffffffn;
const P256_A = P256_P - 3n;
const P256_N = 0xffffffff00000000ffffffffffffffffbce6faada7179e84f3b9cac2fc632551n;
const P256_GX = 0x6b17d1f2e12c4247f8bce6e563a440f277037d812deb33a0f4a13945d898c296n;
const P256_GY = 0x4fe342e2fe1a7f9b8ee7eb4a7c0f9e162bce33576b315ececbb6406837bf51f5n;

type EcPoint = [bigint, bigint] | null;

function modP(n: bigint): bigint {
  const r = n % P256_P;
  return r >= 0n ? r : r + P256_P;
}

function modInvP(a: bigint): bigint {
  let t = 0n;
  let newT = 1n;
  let r = P256_P;
  let newR = modP(a);
  while (newR !== 0n) {
    const q = r / newR;
    [t, newT] = [newT, t - q * newT];
    [r, newR] = [newR, r - q * newR];
  }
  return modP(t);
}

function ecAdd(p1: EcPoint, p2: EcPoint): EcPoint {
  if (!p1) return p2;
  if (!p2) return p1;
  const [x1, y1] = p1;
  const [x2, y2] = p2;
  if (x1 === x2) {
    if (modP(y1 + y2) === 0n) return null;
    const lam = modP((3n * x1 * x1 + P256_A) * modInvP(2n * y1));
    const x3 = modP(lam * lam - 2n * x1);
    const y3 = modP(lam * (x1 - x3) - y1);
    return [x3, y3];
  }
  const lam = modP((y2 - y1) * modInvP(x2 - x1));
  const x3 = modP(lam * lam - x1 - x2);
  const y3 = modP(lam * (x1 - x3) - y1);
  return [x3, y3];
}

function ecMul(k: bigint, point: EcPoint): EcPoint {
  let result: EcPoint = null;
  let addend: EcPoint = point;
  let n = k;
  while (n > 0n) {
    if ((n & 1n) === 1n) result = ecAdd(result, addend);
    addend = ecAdd(addend, addend);
    n >>= 1n;
  }
  return result;
}

function bytesToBigInt(bytes: Uint8Array): bigint {
  let hex = '0x';
  for (let i = 0; i < bytes.length; i++) {
    hex += bytes[i].toString(16).padStart(2, '0');
  }
  return BigInt(hex);
}

function bigIntToBytes32(n: bigint): Uint8Array<ArrayBuffer> {
  const hex = n.toString(16).padStart(64, '0');
  const buf = new ArrayBuffer(32);
  const out = new Uint8Array(buf);
  for (let i = 0; i < 32; i++) {
    out[i] = parseInt(hex.slice(i * 2, i * 2 + 2), 16);
  }
  return out;
}

async function deriveEphemeralEcdhP256(
  uaPublicBytes: Uint8Array<ArrayBuffer>
): Promise<{ asPublicBytes: Uint8Array<ArrayBuffer>; sharedSecret: ArrayBuffer }> {
  try {
    const uaPublicKey = await crypto.subtle.importKey(
      'raw',
      uaPublicBytes,
      { name: 'ECDH', namedCurve: 'P-256' },
      false,
      []
    );
    const asKeyPair = (await crypto.subtle.generateKey(
      { name: 'ECDH', namedCurve: 'P-256' },
      true,
      ['deriveBits']
    )) as CryptoKeyPair;
    const rawAsPub = new Uint8Array(
      (await crypto.subtle.exportKey('raw', asKeyPair.publicKey)) as ArrayBuffer
    );
    const asPubBuf = new ArrayBuffer(rawAsPub.length);
    const asPublicBytes = new Uint8Array(asPubBuf);
    asPublicBytes.set(rawAsPub);
    const sharedSecret = await crypto.subtle.deriveBits(
      { name: 'ECDH', public: uaPublicKey } as unknown as Parameters<SubtleCrypto['deriveBits']>[0],
      asKeyPair.privateKey,
      256
    );
    return { asPublicBytes, sharedSecret };
  } catch {
    // Fallback to pure-BigInt P-256 ECDH
    const uaPoint: EcPoint = [
      bytesToBigInt(uaPublicBytes.subarray(1, 33)),
      bytesToBigInt(uaPublicBytes.subarray(33, 65)),
    ];
    let priv = 0n;
    while (priv <= 0n || priv >= P256_N) {
      const rand = new Uint8Array(32);
      crypto.getRandomValues(rand);
      priv = bytesToBigInt(rand);
    }
    const pubPoint = ecMul(priv, [P256_GX, P256_GY]);
    const sharedPoint = ecMul(priv, uaPoint);
    if (!pubPoint || !sharedPoint) {
      throw new Error('ECDH key derivation failed');
    }
    const asPublicBytes = concatBytes(
      new Uint8Array([0x04]),
      bigIntToBytes32(pubPoint[0]),
      bigIntToBytes32(pubPoint[1])
    );
    const sharedBytes = bigIntToBytes32(sharedPoint[0]);
    return { asPublicBytes, sharedSecret: sharedBytes.buffer };
  }
}

export async function generateVapidKeys(): Promise<VapidKeyPair> {
  const pair = (await crypto.subtle.generateKey(
    { name: 'ECDSA', namedCurve: 'P-256' },
    true,
    ['sign', 'verify']
  )) as CryptoKeyPair;

  const rawPub = new Uint8Array(
    (await crypto.subtle.exportKey('raw', pair.publicKey)) as ArrayBuffer
  );
  const privateJwk = (await crypto.subtle.exportKey('jwk', pair.privateKey)) as JsonWebKey;
  return {
    publicKey: base64UrlEncode(rawPub),
    privateJwk,
  };
}

export function parseVapidKeysFromEnv(
  publicKeyRaw?: string,
  privateKeyRaw?: string
): VapidKeyPair | null {
  const publicKey = publicKeyRaw?.trim();
  const privateRaw = privateKeyRaw?.trim();
  if (!publicKey || !privateRaw) return null;

  if (privateRaw.startsWith('{')) {
    try {
      const parsed = JSON.parse(privateRaw) as JsonWebKey;
      if (parsed && parsed.kty === 'EC' && parsed.crv === 'P-256' && typeof parsed.d === 'string') {
        return { publicKey, privateJwk: parsed };
      }
    } catch {
      return null;
    }
    return null;
  }

  // Raw base64url VAPID public (65 bytes: 0x04 || x(32) || y(32)) + private scalar d (32 bytes)
  try {
    const pubBytes = base64UrlDecode(publicKey);
    const privBytes = base64UrlDecode(privateRaw);
    if (pubBytes.length !== 65 || pubBytes[0] !== 0x04 || privBytes.length !== 32) {
      return null;
    }
    const x = base64UrlEncode(pubBytes.subarray(1, 33));
    const y = base64UrlEncode(pubBytes.subarray(33, 65));
    const d = base64UrlEncode(privBytes);
    return {
      publicKey,
      privateJwk: {
        kty: 'EC',
        crv: 'P-256',
        x,
        y,
        d,
        ext: true,
      },
    };
  } catch {
    return null;
  }
}

export async function signVapidJwt(
  audience: string,
  subject: string,
  privateJwk: JsonWebKey
): Promise<string> {
  const headerB64 = base64UrlEncode(encoder.encode(JSON.stringify({ typ: 'JWT', alg: 'ES256' })));
  const exp = Math.floor(Date.now() / 1000) + 12 * 60 * 60;
  const claimsB64 = base64UrlEncode(
    encoder.encode(JSON.stringify({ aud: audience, exp, sub: subject }))
  );
  const unsigned = `${headerB64}.${claimsB64}`;

  const key = await crypto.subtle.importKey(
    'jwk',
    { ...privateJwk, key_ops: ['sign'] },
    { name: 'ECDSA', namedCurve: 'P-256' },
    false,
    ['sign']
  );

  const signature = new Uint8Array(
    await crypto.subtle.sign(
      { name: 'ECDSA', hash: 'SHA-256' },
      key,
      encoder.encode(unsigned)
    )
  );

  return `${unsigned}.${base64UrlEncode(signature)}`;
}

export async function encryptWebPushPayload(
  subscription: PushSubscriptionData,
  plaintext: string
): Promise<Uint8Array<ArrayBuffer>> {
  const uaPublicBytes = base64UrlDecode(subscription.keys.p256dh);
  const authSecret = base64UrlDecode(subscription.keys.auth);

  if (uaPublicBytes.length !== 65 || uaPublicBytes[0] !== 0x04) {
    throw new Error('Invalid p256dh public key');
  }
  if (authSecret.length !== 16) {
    throw new Error('Invalid auth secret');
  }

  const { asPublicBytes, sharedSecret: ecdhSecretBits } =
    await deriveEphemeralEcdhP256(uaPublicBytes);

  const ikmSource = await crypto.subtle.importKey('raw', ecdhSecretBits, 'HKDF', false, [
    'deriveBits',
  ]);
  const keyInfo = concatBytes(encoder.encode('WebPush: info\0'), uaPublicBytes, asPublicBytes);
  const ikmBits = await crypto.subtle.deriveBits(
    { name: 'HKDF', hash: 'SHA-256', salt: authSecret, info: keyInfo },
    ikmSource,
    256
  );

  const salt = new Uint8Array(new ArrayBuffer(16));
  crypto.getRandomValues(salt);

  const prkKey = await crypto.subtle.importKey('raw', ikmBits, 'HKDF', false, ['deriveBits']);
  const cekBits = await crypto.subtle.deriveBits(
    {
      name: 'HKDF',
      hash: 'SHA-256',
      salt,
      info: encoder.encode('Content-Encoding: aes128gcm\0'),
    },
    prkKey,
    128
  );
  const nonceBits = await crypto.subtle.deriveBits(
    {
      name: 'HKDF',
      hash: 'SHA-256',
      salt,
      info: encoder.encode('Content-Encoding: nonce\0'),
    },
    prkKey,
    96
  );

  const cekKey = await crypto.subtle.importKey('raw', cekBits, 'AES-GCM', false, ['encrypt']);
  const paddedPlaintext = concatBytes(encoder.encode(plaintext), new Uint8Array([0x02]));
  const ciphertext = new Uint8Array(
    await crypto.subtle.encrypt(
      { name: 'AES-GCM', iv: new Uint8Array(nonceBits) },
      cekKey,
      paddedPlaintext
    )
  );

  // RFC 8188 aes128gcm content-coding header: salt(16) || rs(4) || idlen(1) || keyid(65)
  const recordSizeBuf = new ArrayBuffer(4);
  new DataView(recordSizeBuf).setUint32(0, 4096, false);
  const header = concatBytes(
    salt,
    new Uint8Array(recordSizeBuf),
    new Uint8Array([asPublicBytes.length]),
    asPublicBytes
  );

  return concatBytes(header, ciphertext);
}

export async function sendWebPush(
  subscription: PushSubscriptionData,
  payload: PushNotificationPayload,
  vapid: VapidKeyPair,
  subject: string,
  ttl = 60
): Promise<WebPushSendResult> {
  try {
    const endpointUrl = new URL(subscription.endpoint);
    if (endpointUrl.protocol !== 'https:') {
      return { ok: false, status: 400, gone: true, error: 'Non-HTTPS push endpoint' };
    }

    const body = await encryptWebPushPayload(subscription, JSON.stringify(payload));
    const jwt = await signVapidJwt(endpointUrl.origin, subject, vapid.privateJwk);

    const response = await fetch(subscription.endpoint, {
      method: 'POST',
      headers: {
        Authorization: `vapid t=${jwt}, k=${vapid.publicKey}`,
        'Content-Encoding': 'aes128gcm',
        'Content-Type': 'application/octet-stream',
        TTL: String(ttl),
        Urgency: 'high',
      },
      body,
    });

    if (response.ok) {
      return { ok: true, status: response.status, gone: false };
    }

    const gone = response.status === 404 || response.status === 410;
    let errorText = '';
    try {
      errorText = (await response.text()).slice(0, 200);
    } catch {
      // ignore
    }
    return { ok: false, status: response.status, gone, error: errorText || `HTTP ${response.status}` };
  } catch (err) {
    return {
      ok: false,
      status: 0,
      gone: false,
      error: err instanceof Error ? err.message : 'Push delivery failed',
    };
  }
}
