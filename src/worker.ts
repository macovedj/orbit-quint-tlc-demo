import { floors, formatRoomTitle, signal, type Avatar, type ChatMessage } from './model';
import {
  generateVapidKeys,
  parseVapidKeysFromEnv,
  sendWebPush,
  type PushNotificationPayload,
  type PushSubscriptionData,
  type VapidKeyPair,
} from './webpush';

type Scope = 'room' | 'nearby';

type Reaction = { emoji: string; time: number };

type ClientAttachment = {
  sessionId: string;
  deviceId?: string;
  avatar?: Avatar;
};

type ClientSession = {
  sessionId: string;
  deviceId?: string;
  avatar?: Avatar;
};

type RoomMeta = {
  roomSlug?: string;
  title?: string;
  hostName?: string;
  origin?: string;
  createdAt?: number;
};

type StoredPushSubscription = {
  endpoint: string;
  keys: {
    p256dh: string;
    auth: string;
  };
  deviceId: string;
  name?: string;
  createdAt: number;
};

type IceServer = {
  urls: string | string[];
  username?: string;
  credential?: string;
};

type IncomingEvent =
  | { type: 'hello'; avatar: unknown; deviceId?: unknown }
  | { type: 'avatar'; avatar: unknown }
  | { type: 'chat'; text: unknown; scope: unknown }
  | { type: 'react'; emoji: unknown }
  | { type: 'signal'; target: unknown; data: unknown }
  | { type: 'ping' };

export interface Env {
  OFFICE_ROOM: DurableObjectNamespace;
  ASSETS: Fetcher;
  CF_TURN_KEY_ID?: string;
  CF_TURN_API_TOKEN?: string;
  VAPID_PUBLIC_KEY?: string;
  VAPID_PRIVATE_KEY?: string;
  VAPID_SUBJECT?: string;
}

const VAPID_DO_NAME = '__olympia_vapid__';

function validatePushSubscription(value: unknown): PushSubscriptionData | null {
  if (!isRecord(value)) return null;
  const endpoint = asSafeString(value.endpoint, 2000);
  if (!endpoint) return null;
  try {
    const parsed = new URL(endpoint);
    if (parsed.protocol !== 'https:') return null;
  } catch {
    return null;
  }
  if (!isRecord(value.keys)) return null;
  const p256dh = asSafeString(value.keys.p256dh, 256);
  const auth = asSafeString(value.keys.auth, 128);
  if (!p256dh || !auth) return null;
  return { endpoint, keys: { p256dh, auth } };
}

async function resolveVapidKeys(env: Env): Promise<VapidKeyPair> {
  const fromEnv = parseVapidKeysFromEnv(env.VAPID_PUBLIC_KEY, env.VAPID_PRIVATE_KEY);
  if (fromEnv) return fromEnv;

  const id = env.OFFICE_ROOM.idFromName(VAPID_DO_NAME);
  const stub = env.OFFICE_ROOM.get(id);
  const res = await stub.fetch(new Request('https://room.internal/vapid-keys', { method: 'GET' }));
  if (!res.ok) {
    throw new Error('Failed to load VAPID keys');
  }
  const data = (await res.json()) as { ok?: boolean; publicKey?: string; privateJwk?: JsonWebKey };
  if (!data.publicKey || !data.privateJwk) {
    throw new Error('Invalid VAPID keys response');
  }
  return { publicKey: data.publicKey, privateJwk: data.privateJwk };
}

function resolveVapidSubject(env: Env, _origin?: string): string {
  const fromEnv = env.VAPID_SUBJECT?.trim();
  if (fromEnv && (fromEnv.startsWith('mailto:') || fromEnv.startsWith('https://'))) {
    return fromEnv;
  }
  return 'mailto:notifications@olympia.academy';
}

const DEFAULT_STUN: IceServer[] = [
  {
    urls: [
      'stun:stun.cloudflare.com:3478',
      'stun:stun.l.google.com:19302',
      'stun:stun1.l.google.com:19302',
    ],
  },
];

function json(data: unknown, init?: ResponseInit): Response {
  return new Response(JSON.stringify(data), {
    ...init,
    headers: {
      'content-type': 'application/json; charset=utf-8',
      ...(init?.headers ?? {}),
    },
  });
}

function isRecord(value: unknown): value is Record<string, unknown> {
  return typeof value === 'object' && value !== null;
}

function asSafeString(value: unknown, max = 120): string | null {
  if (typeof value !== 'string') return null;
  const trimmed = value.trim();
  if (!trimmed || trimmed.length > max) return null;
  return trimmed;
}

function isFloor(value: unknown): value is Avatar['floor'] {
  return value === 'office' || value === 'rooftop' || value === 'hall';
}

function isFiniteNumber(value: unknown): value is number {
  return typeof value === 'number' && Number.isFinite(value);
}

function validateAvatar(value: unknown): Avatar | null {
  if (!isRecord(value)) return null;

  const id = asSafeString(value.id, 64);
  const name = asSafeString(value.name, 80);
  const role = typeof value.role === 'string' && value.role.trim().length <= 80 ? value.role.trim() : null;
  const color = asSafeString(value.color, 40);
  const emoji = asSafeString(value.emoji, 24);
  const status = asSafeString(value.status, 120);

  if (!id || !name || role === null || !color || !emoji || !status) return null;
  if (!isFiniteNumber(value.x) || !isFiniteNumber(value.y)) return null;
  if (!isFloor(value.floor)) return null;
  if (typeof value.mic !== 'boolean') return null;
  if (typeof value.camera !== 'boolean') return null;
  if (typeof value.sharing !== 'boolean') return null;

  const avatar: Avatar = {
    id,
    name,
    role,
    color,
    emoji,
    status,
    x: value.x,
    y: value.y,
    floor: value.floor,
    mic: value.mic,
    camera: value.camera,
    sharing: value.sharing,
  };

  return avatar;
}

async function getRtcConfig(env: Env): Promise<{ iceServers: IceServer[]; hasTurn: boolean }> {
  const keyId = env.CF_TURN_KEY_ID?.trim();
  const apiToken = env.CF_TURN_API_TOKEN?.trim();
  if (!keyId || !apiToken) {
    return { iceServers: DEFAULT_STUN, hasTurn: false };
  }

  try {
    const res = await fetch(
      `https://rtc.live.cloudflare.com/v1/turn/keys/${encodeURIComponent(keyId)}/credentials/generate-ice-servers`,
      {
        method: 'POST',
        headers: {
          Authorization: `Bearer ${apiToken}`,
          'Content-Type': 'application/json',
        },
        body: JSON.stringify({ ttl: 3600 }),
      }
    );

    if (!res.ok) {
      return { iceServers: DEFAULT_STUN, hasTurn: false };
    }

    const data = (await res.json()) as { iceServers?: IceServer | IceServer[] };
    const rawExtra = data.iceServers
      ? Array.isArray(data.iceServers)
        ? data.iceServers
        : [data.iceServers]
      : [];

    const extra: IceServer[] = [];
    for (const server of rawExtra) {
      if (!server || typeof server !== 'object') continue;
      const rawUrls = Array.isArray(server.urls) ? server.urls : [server.urls];
      const filteredUrls = rawUrls.filter(
        (u): u is string => typeof u === 'string' && !/:53(?:$|\?)/i.test(u),
      );
      if (filteredUrls.length === 0) continue;
      extra.push({ ...server, urls: filteredUrls });
    }

    const hasTurn = extra.some((server) => {
      const list = Array.isArray(server.urls) ? server.urls : [server.urls];
      return list.some((u) => u.startsWith('turn:') || u.startsWith('turns:'));
    });

    if (!hasTurn) {
      return { iceServers: DEFAULT_STUN, hasTurn: false };
    }

    return {
      iceServers: [...DEFAULT_STUN, ...extra],
      hasTurn: true,
    };
  } catch {
    return { iceServers: DEFAULT_STUN, hasTurn: false };
  }
}

export class OfficeRoom {
  private readonly state: DurableObjectState;
  private readonly env: Env;
  private readonly sessions = new Map<WebSocket, ClientSession>();
  private readonly peersById = new Map<string, WebSocket>();
  private readonly reactions: Record<string, Reaction> = {};
  private readonly messages: ChatMessage[] = [];
  private meta: RoomMeta = {};
  private metaLoaded = false;
  private pushSubs: Record<string, StoredPushSubscription> = {};
  private pushSubsLoaded = false;

  constructor(state: DurableObjectState, env: Env) {
    this.state = state;
    this.env = env;
    for (const ws of this.state.getWebSockets()) {
      const attachment = ws.deserializeAttachment() as ClientAttachment | null;
      const session: ClientSession = {
        sessionId: attachment?.sessionId ?? crypto.randomUUID(),
        deviceId: attachment?.deviceId,
        avatar: attachment?.avatar,
      };
      this.sessions.set(ws, session);
      if (session.avatar) {
        this.peersById.set(session.avatar.id, ws);
      }
    }
  }

  private async loadMeta(): Promise<RoomMeta> {
    if (this.metaLoaded) return this.meta;
    this.metaLoaded = true;
    try {
      const stored = await this.state.storage.get<RoomMeta>('meta');
      if (stored && isRecord(stored)) {
        this.meta = stored;
      }
    } catch {
      // storage unavailable
    }
    return this.meta;
  }

  private async saveMeta(patch: RoomMeta): Promise<RoomMeta> {
    await this.loadMeta();
    const next: RoomMeta = { ...this.meta };
    if (typeof patch.roomSlug === 'string') {
      const roomSlug = asSafeString(patch.roomSlug, 64);
      if (roomSlug) next.roomSlug = roomSlug;
    }
    if (typeof patch.title === 'string') {
      const title = asSafeString(patch.title, 80);
      if (title) next.title = title;
    }
    if (typeof patch.hostName === 'string') {
      const hostName = asSafeString(patch.hostName, 80);
      if (hostName) next.hostName = hostName;
    }
    if (typeof patch.origin === 'string') {
      const origin = asSafeString(patch.origin, 200);
      if (origin && (origin.startsWith('https://') || origin.startsWith('http://'))) {
        next.origin = origin;
      }
    }
    if (!next.createdAt) {
      next.createdAt = Date.now();
    }
    this.meta = next;
    try {
      await this.state.storage.put('meta', next);
    } catch {
      // storage unavailable
    }
    return next;
  }

  private async loadPushSubs(): Promise<Record<string, StoredPushSubscription>> {
    if (this.pushSubsLoaded) return this.pushSubs;
    this.pushSubsLoaded = true;
    try {
      const stored = await this.state.storage.get<Record<string, StoredPushSubscription>>('push_subs');
      if (stored && isRecord(stored)) {
        this.pushSubs = stored;
      }
    } catch {
      // storage unavailable
    }
    return this.pushSubs;
  }

  private async savePushSubs(subs: Record<string, StoredPushSubscription>): Promise<void> {
    this.pushSubs = subs;
    try {
      await this.state.storage.put('push_subs', subs);
    } catch {
      // storage unavailable
    }
  }

  private buildNotificationUrl(meta: RoomMeta): string {
    const slug = meta.roomSlug;
    if (!slug) return '/';
    const params = new URLSearchParams();
    params.set('room', slug);
    if (meta.hostName) params.set('host', meta.hostName);
    if (meta.title) params.set('title', meta.title);
    return `/?${params.toString()}`;
  }

  private async notifyRoomSubscribers(
    buildPayload: (meta: RoomMeta, roomTitle: string) => PushNotificationPayload,
    excludeDeviceId?: string
  ): Promise<void> {
    const subs = await this.loadPushSubs();
    const entries = Object.values(subs).filter(
      (sub) => !excludeDeviceId || sub.deviceId !== excludeDeviceId
    );
    if (entries.length === 0) return;

    const meta = await this.loadMeta();
    const roomTitle =
      meta.title || (meta.roomSlug ? formatRoomTitle(meta.roomSlug, meta.hostName) : 'Olympia Academy');
    const payload = buildPayload(meta, roomTitle);

    let vapid: VapidKeyPair;
    try {
      vapid = await resolveVapidKeys(this.env);
    } catch {
      return;
    }

    const subject = resolveVapidSubject(this.env, meta.origin);
    const deadEndpoints: string[] = [];

    await Promise.all(
      entries.map(async (sub) => {
        const result = await sendWebPush(sub, payload, vapid, subject, 120);
        if (result.gone) {
          deadEndpoints.push(sub.endpoint);
        }
      })
    );

    if (deadEndpoints.length > 0) {
      const current = { ...(await this.loadPushSubs()) };
      let changed = false;
      for (const ep of deadEndpoints) {
        if (ep in current) {
          delete current[ep];
          changed = true;
        }
      }
      if (changed) {
        await this.savePushSubs(current);
      }
    }
  }

  private roomInfoPayload(room: string, meta: RoomMeta) {
    const peers = this.currentPeers().map((p) => ({
      id: p.id,
      name: p.name,
      role: p.role,
      color: p.color,
      emoji: p.emoji,
      status: p.status,
      floor: p.floor,
    }));
    return {
      ok: true,
      room,
      title: meta.title,
      hostName: meta.hostName ?? peers[0]?.name,
      count: peers.length,
      peers,
      time: Date.now(),
    };
  }

  async fetch(request: Request): Promise<Response> {
    const url = new URL(request.url);

    if (url.pathname === '/vapid-keys') {
      let keys = await this.state.storage.get<VapidKeyPair>('vapid_keys');
      if (!keys || !keys.publicKey || !keys.privateJwk) {
        keys = await generateVapidKeys();
        await this.state.storage.put('vapid_keys', keys);
      }
      return json({ ok: true, publicKey: keys.publicKey, privateJwk: keys.privateJwk });
    }

    if (url.pathname.endsWith('/health')) {
      return json({
        ok: true,
        roomPeers: this.peersById.size,
        sockets: this.sessions.size,
        time: Date.now(),
      });
    }

    if (url.pathname.endsWith('/info')) {
      const room = url.searchParams.get('room') ?? '';
      const origin = url.searchParams.get('origin') ?? undefined;
      if (request.method === 'POST') {
        let body: unknown = null;
        try {
          body = await request.json();
        } catch {
          return json({ ok: false, error: 'invalid_json' }, { status: 400 });
        }
        const patch: RoomMeta = isRecord(body)
          ? {
              roomSlug: room || undefined,
              origin,
              title: typeof body.title === 'string' ? body.title : undefined,
              hostName: typeof body.hostName === 'string' ? body.hostName : undefined,
            }
          : { roomSlug: room || undefined, origin };
        const meta = await this.saveMeta(patch);
        return json(this.roomInfoPayload(room, meta), {
          headers: { 'cache-control': 'no-store' },
        });
      }

      const meta = await this.loadMeta();
      return json(this.roomInfoPayload(room, meta), {
        headers: { 'cache-control': 'no-store' },
      });
    }

    if (url.pathname.endsWith('/push/subscribe')) {
      if (request.method !== 'POST') {
        return new Response('Method not allowed', { status: 405 });
      }
      const room = url.searchParams.get('room') ?? '';
      const origin = url.searchParams.get('origin') ?? undefined;
      let body: unknown = null;
      try {
        body = await request.json();
      } catch {
        return json({ ok: false, error: 'invalid_json' }, { status: 400 });
      }
      if (!isRecord(body)) {
        return json({ ok: false, error: 'invalid_body' }, { status: 400 });
      }
      const sub = validatePushSubscription(body.subscription);
      const deviceId = asSafeString(body.deviceId, 80);
      if (!sub || !deviceId) {
        return json({ ok: false, error: 'invalid_subscription' }, { status: 400 });
      }
      const name = typeof body.name === 'string' ? asSafeString(body.name, 80) ?? undefined : undefined;
      await this.saveMeta({
        roomSlug: room || undefined,
        origin,
        title: typeof body.title === 'string' ? body.title : undefined,
        hostName: typeof body.hostName === 'string' ? body.hostName : undefined,
      });

      const subs = { ...(await this.loadPushSubs()) };
      subs[sub.endpoint] = {
        endpoint: sub.endpoint,
        keys: sub.keys,
        deviceId,
        name,
        createdAt: Date.now(),
      };
      // Cap stored subscriptions per room to 100 (evict oldest if needed).
      const keys = Object.keys(subs);
      if (keys.length > 100) {
        keys
          .sort((a, b) => subs[a].createdAt - subs[b].createdAt)
          .slice(0, keys.length - 100)
          .forEach((ep) => delete subs[ep]);
      }
      await this.savePushSubs(subs);
      return json({ ok: true, count: Object.keys(subs).length }, { headers: { 'cache-control': 'no-store' } });
    }

    if (url.pathname.endsWith('/push/unsubscribe')) {
      if (request.method !== 'POST') {
        return new Response('Method not allowed', { status: 405 });
      }
      let body: unknown = null;
      try {
        body = await request.json();
      } catch {
        return json({ ok: false, error: 'invalid_json' }, { status: 400 });
      }
      const endpoint = isRecord(body) ? asSafeString(body.endpoint, 2000) : null;
      if (!endpoint) {
        return json({ ok: false, error: 'invalid_endpoint' }, { status: 400 });
      }
      const subs = { ...(await this.loadPushSubs()) };
      delete subs[endpoint];
      await this.savePushSubs(subs);
      return json({ ok: true, count: Object.keys(subs).length }, { headers: { 'cache-control': 'no-store' } });
    }

    if (url.pathname.endsWith('/push/test')) {
      if (request.method !== 'POST') {
        return new Response('Method not allowed', { status: 405 });
      }
      const room = url.searchParams.get('room') ?? '';
      const origin = url.searchParams.get('origin') ?? undefined;
      let body: unknown = null;
      try {
        body = await request.json();
      } catch {
        return json({ ok: false, error: 'invalid_json' }, { status: 400 });
      }
      if (!isRecord(body)) {
        return json({ ok: false, error: 'invalid_body' }, { status: 400 });
      }
      const subs = await this.loadPushSubs();
      const directSub = validatePushSubscription(body.subscription);
      const endpoint = typeof body.endpoint === 'string' ? body.endpoint.trim() : directSub?.endpoint;
      const targetSub = directSub ?? (endpoint ? subs[endpoint] : undefined);
      if (!targetSub) {
        return json({ ok: false, error: 'not_subscribed' }, { status: 404 });
      }
      const meta = await this.saveMeta({ roomSlug: room || undefined, origin });
      const roomTitle =
        meta.title || (meta.roomSlug ? formatRoomTitle(meta.roomSlug, meta.hostName) : 'Olympia Academy');
      const vapid = await resolveVapidKeys(this.env);
      const subject = resolveVapidSubject(this.env, meta.origin);
      const result = await sendWebPush(
        targetSub,
        {
          title: `Olympia Academy · ${roomTitle}`,
          body: 'Push notifications are active for this room.',
          url: this.buildNotificationUrl(meta),
          tag: `test-${meta.roomSlug || 'room'}-${Date.now()}`,
          roomId: meta.roomSlug,
          force: true,
        },
        vapid,
        subject,
        60
      );
      if (result.gone) {
        const nextSubs = { ...subs };
        delete nextSubs[targetSub.endpoint];
        await this.savePushSubs(nextSubs);
      }
      return json(
        { ok: result.ok, status: result.status, gone: result.gone, error: result.error },
        { status: result.ok ? 200 : 502, headers: { 'cache-control': 'no-store' } }
      );
    }

    if (request.headers.get('Upgrade') !== 'websocket') {
      return new Response('Expected websocket upgrade', { status: 426 });
    }

    const roomSlug = url.pathname.match(/^\/room\/([a-zA-Z0-9_-]{1,64})\/ws$/)?.[1] ?? url.searchParams.get('room') ?? undefined;
    if (roomSlug) {
      this.state.waitUntil(this.saveMeta({ roomSlug, origin: url.origin }));
    }

    const pair = new WebSocketPair();
    const client = pair[0];
    const server = pair[1];

    const session: ClientSession = { sessionId: crypto.randomUUID() };
    this.sessions.set(server, session);
    this.state.acceptWebSocket(server);
    server.serializeAttachment({ sessionId: session.sessionId } satisfies ClientAttachment);

    return new Response(null, { status: 101, webSocket: client });
  }

  webSocketMessage(ws: WebSocket, message: string | ArrayBuffer): void {
    const text = typeof message === 'string' ? message : new TextDecoder().decode(message);
    let event: IncomingEvent;

    try {
      event = JSON.parse(text) as IncomingEvent;
    } catch {
      this.send(ws, { type: 'error', error: 'invalid_json' });
      return;
    }

    if (!isRecord(event) || typeof event.type !== 'string') {
      this.send(ws, { type: 'error', error: 'invalid_event' });
      return;
    }

    switch (event.type) {
      case 'hello': {
        const avatar = validateAvatar(event.avatar);
        if (!avatar) {
          this.send(ws, { type: 'error', error: 'invalid_avatar' });
          return;
        }
        const deviceId = typeof event.deviceId === 'string' ? asSafeString(event.deviceId, 80) ?? undefined : undefined;
        this.upsertAvatar(ws, avatar, deviceId);
        return;
      }

      case 'avatar': {
        const avatar = validateAvatar(event.avatar);
        if (!avatar) {
          this.send(ws, { type: 'error', error: 'invalid_avatar' });
          return;
        }
        this.updateAvatar(ws, avatar);
        return;
      }

      case 'chat': {
        this.handleChat(ws, event.text, event.scope);
        return;
      }

      case 'react': {
        this.handleReact(ws, event.emoji);
        return;
      }

      case 'signal': {
        this.handleSignal(ws, event.target, event.data);
        return;
      }

      case 'ping': {
        this.send(ws, { type: 'pong', time: Date.now() });
        return;
      }

      default: {
        this.send(ws, { type: 'error', error: 'unknown_event' });
      }
    }
  }

  webSocketClose(ws: WebSocket): void {
    this.dropSession(ws);
    if (ws.readyState === WebSocket.CLOSING) ws.close(1000, 'Closed');
  }

  webSocketError(ws: WebSocket): void {
    this.dropSession(ws);
  }

  private currentPeers(): Avatar[] {
    const peers: Avatar[] = [];
    for (const session of this.sessions.values()) {
      if (session.avatar) peers.push(session.avatar);
    }
    return peers;
  }

  private upsertAvatar(ws: WebSocket, avatar: Avatar, deviceId?: string): void {
    const session = this.sessions.get(ws);
    if (!session) return;

    if (session.avatar && session.avatar.id !== avatar.id) {
      this.peersById.delete(session.avatar.id);
    }

    const existingWs = this.peersById.get(avatar.id);
    if (existingWs && existingWs !== ws) {
      existingWs.close(4001, 'duplicate_session');
      this.dropSession(existingWs);
    }

    const wasKnown = !!session.avatar;
    session.avatar = avatar;
    if (deviceId) session.deviceId = deviceId;
    this.peersById.set(avatar.id, ws);
    ws.serializeAttachment({
      sessionId: session.sessionId,
      deviceId: session.deviceId,
      avatar,
    } satisfies ClientAttachment);

    this.send(ws, {
      type: 'snapshot',
      peers: this.currentPeers(),
      messages: this.messages,
      reactions: this.reactions,
    });

    this.broadcast(
      ws,
      wasKnown ? { type: 'peer_updated', avatar } : { type: 'peer_joined', avatar }
    );

    if (!wasKnown) {
      const floorName = floors[avatar.floor]?.name ?? 'Main Office';
      this.state.waitUntil(
        this.notifyRoomSubscribers(
          (meta, roomTitle) => ({
            title: `${avatar.name} entered ${roomTitle}`,
            body: `Step inside to meet them in ${floorName}.`,
            url: this.buildNotificationUrl(meta),
            tag: `join-${meta.roomSlug || 'room'}-${Date.now()}`,
            roomId: meta.roomSlug,
          }),
          session.deviceId
        )
      );
    }
  }

  private updateAvatar(ws: WebSocket, avatar: Avatar): void {
    const session = this.sessions.get(ws);
    if (!session?.avatar) {
      this.send(ws, { type: 'error', error: 'hello_required' });
      return;
    }

    if (session.avatar.id !== avatar.id) {
      this.send(ws, { type: 'error', error: 'avatar_id_mismatch' });
      return;
    }

    session.avatar = avatar;
    ws.serializeAttachment({
      sessionId: session.sessionId,
      deviceId: session.deviceId,
      avatar,
    } satisfies ClientAttachment);
    this.broadcast(ws, { type: 'peer_updated', avatar });
  }

  private handleChat(ws: WebSocket, text: unknown, scope: unknown): void {
    const session = this.sessions.get(ws);
    if (!session?.avatar) {
      this.send(ws, { type: 'error', error: 'hello_required' });
      return;
    }

    const body = asSafeString(text, 500);
    if (!body) {
      this.send(ws, { type: 'error', error: 'invalid_chat' });
      return;
    }

    if (scope !== 'room' && scope !== 'nearby') {
      this.send(ws, { type: 'error', error: 'invalid_scope' });
      return;
    }

    const from = session.avatar;
    const message: ChatMessage = {
      id: crypto.randomUUID(),
      sender: from.id,
      name: from.name,
      text: body,
      scope,
      floor: from.floor,
      time: Date.now(),
    };

    if (scope === 'room') {
      this.messages.push(message);
      if (this.messages.length > 100) this.messages.shift();
      this.broadcast(null, { type: 'chat', message });
      this.state.waitUntil(
        this.notifyRoomSubscribers(
          (meta, roomTitle) => ({
            title: `${from.name} · ${roomTitle}`,
            body: body.length > 140 ? `${body.slice(0, 137)}…` : body,
            url: this.buildNotificationUrl(meta),
            tag: `chat-${meta.roomSlug || 'room'}-${Date.now()}`,
            roomId: meta.roomSlug,
          }),
          session.deviceId
        )
      );
      return;
    }

    this.send(ws, { type: 'chat', message });
    for (const [targetWs, targetSession] of Array.from(this.sessions.entries())) {
      if (targetWs === ws || !targetSession.avatar) continue;
      const strength = signal(from, targetSession.avatar);
      if (strength > 0) {
        this.send(targetWs, { type: 'chat', message });
      }
    }
  }

  private handleReact(ws: WebSocket, emoji: unknown): void {
    const session = this.sessions.get(ws);
    if (!session?.avatar) {
      this.send(ws, { type: 'error', error: 'hello_required' });
      return;
    }

    const value = asSafeString(emoji, 32);
    if (!value) {
      this.send(ws, { type: 'error', error: 'invalid_emoji' });
      return;
    }

    const reaction: Reaction = { emoji: value, time: Date.now() };
    this.reactions[session.avatar.id] = reaction;
    this.broadcast(null, { type: 'reaction', id: session.avatar.id, ...reaction });
  }

  private handleSignal(ws: WebSocket, target: unknown, data: unknown): void {
    const session = this.sessions.get(ws);
    if (!session?.avatar) {
      this.send(ws, { type: 'error', error: 'hello_required' });
      return;
    }

    const targetId = asSafeString(target, 64);
    if (!targetId) {
      this.send(ws, { type: 'error', error: 'invalid_target' });
      return;
    }

    const targetWs = this.peersById.get(targetId);
    if (!targetWs) return;

    this.send(targetWs, {
      type: 'signal',
      from: session.avatar.id,
      data,
    });
  }

  private dropSession(ws: WebSocket): void {
    const session = this.sessions.get(ws);
    if (!session) return;
    this.sessions.delete(ws);

    if (session.avatar) {
      this.peersById.delete(session.avatar.id);
      delete this.reactions[session.avatar.id];
      this.broadcast(ws, { type: 'peer_left', id: session.avatar.id });
    }
  }

  private send(ws: WebSocket, payload: unknown): void {
    try {
      ws.send(JSON.stringify(payload));
    } catch {
      this.dropSession(ws);
    }
  }

  private broadcast(exclude: WebSocket | null, payload: unknown): void {
    for (const ws of Array.from(this.sessions.keys())) {
      if (exclude && ws === exclude) continue;
      this.send(ws, payload);
    }
  }
}

export default {
  async fetch(request, env): Promise<Response> {
    const url = new URL(request.url);

    if (url.pathname === '/health') {
      return json({ ok: true, service: 'orbit-office' });
    }

    if (request.method === 'GET' && url.pathname === '/rtc-config') {
      return json(await getRtcConfig(env), {
        headers: { 'cache-control': 'no-store' },
      });
    }

    if (request.method === 'GET' && url.pathname === '/push/public-key') {
      try {
        const vapid = await resolveVapidKeys(env);
        return json(
          { ok: true, publicKey: vapid.publicKey },
          { headers: { 'cache-control': 'no-store' } }
        );
      } catch {
        return json({ ok: false, error: 'vapid_unavailable' }, { status: 500 });
      }
    }

    const match = url.pathname.match(
      /^\/room\/([a-zA-Z0-9_-]{1,64})\/(ws|health|info|push\/subscribe|push\/unsubscribe|push\/test)$/
    );
    if (!match) {
      const assetRes = await env.ASSETS.fetch(request);
      if (url.pathname === '/sw.js' || url.pathname === '/manifest.webmanifest') {
        const headers = new Headers(assetRes.headers);
        if (url.pathname === '/sw.js') {
          headers.set('cache-control', 'no-cache');
        } else {
          headers.set('content-type', 'application/manifest+json; charset=utf-8');
        }
        return new Response(assetRes.body, {
          status: assetRes.status,
          statusText: assetRes.statusText,
          headers,
        });
      }
      return assetRes;
    }

    const room = match[1];
    const endpoint = match[2];

    if (!room || room.length > 80 || room === VAPID_DO_NAME) {
      return json({ ok: false, error: 'invalid_room' }, { status: 400 });
    }

    const id = env.OFFICE_ROOM.idFromName(room);
    const stub = env.OFFICE_ROOM.get(id);

    if (endpoint === 'health') {
      return stub.fetch(new Request('https://room.internal/health', { method: 'GET' }));
    }

    if (endpoint === 'info') {
      if (request.method !== 'GET' && request.method !== 'POST') {
        return new Response('Method not allowed', { status: 405 });
      }
      return stub.fetch(
        new Request(
          `https://room.internal/info?room=${encodeURIComponent(room)}&origin=${encodeURIComponent(url.origin)}`,
          {
            method: request.method,
            headers: request.method === 'POST' ? { 'content-type': 'application/json' } : undefined,
            body: request.method === 'POST' ? request.body : undefined,
          }
        )
      );
    }

    if (
      endpoint === 'push/subscribe' ||
      endpoint === 'push/unsubscribe' ||
      endpoint === 'push/test'
    ) {
      if (request.method !== 'POST') {
        return new Response('Method not allowed', { status: 405 });
      }
      return stub.fetch(
        new Request(
          `https://room.internal/${endpoint}?room=${encodeURIComponent(room)}&origin=${encodeURIComponent(url.origin)}`,
          {
            method: 'POST',
            headers: { 'content-type': 'application/json' },
            body: request.body,
          }
        )
      );
    }

    if (request.headers.get('Upgrade') !== 'websocket') {
      return new Response('Expected websocket upgrade', { status: 426 });
    }

    return stub.fetch(request);
  },
} satisfies ExportedHandler<Env>;
