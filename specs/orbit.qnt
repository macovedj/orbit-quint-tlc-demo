// -*- mode: Bluespec; -*-
/**
 * Distributed protocol specification for Orbit / Olympia Academy.
 *
 * Complements the existing Lean 4 proofs in `lean/Orbit/`:
 *   - `lean/Orbit/Acoustic.lean`    proves static floorplan & signal geometry
 *   - `lean/Orbit/RoomSession.lean` proves single-step sequential bijection
 *
 * This Quint spec models the asynchronous multi-client protocol across:
 *   - `src/worker.ts`  (`OfficeRoom` Durable Object, Hibernatable WebSockets,
 *                       nearby/room chat, WebRTC signaling relay, Web Push)
 *   - `src/useRoom.ts` (reconnecting WS client, 65ms avatar throttle,
 *                       backgrounded desktop notifications)
 *   - `src/useMedia.ts` (proximity-gated RTCPeerConnection, initiator/polite
 *                        roles, pendingSignalsRef queue, error closePeer)
 *   - `public/sw.js`   (Service Worker push display & deduplication)
 *
 * Instantiate `orbitProtocol` with `FIXES = Set()` (`orbitAsBuilt`) to verify
 * the current `a40b114` implementation and find real counterexamples, or with
 * `FIXES = ALL_FIXES` (`orbitRepaired`) to verify the repaired protocol.
 */

module orbitFixes {
  /// All six protocol repairs modeled in `orbitProtocol`:
  /// - "flushAvatarBeforeNearby": flush pending throttled avatar update before
  ///     sending `nearby` chat (and filter on receiver's current acoustic zone).
  /// - "serverGateSignal": check `signal(from, target) > 0` inside
  ///     `OfficeRoom.handleSignal` before relaying WebRTC offers/ICE.
  /// - "silentTakeover": on duplicate-session reconnect (`existingWs !== ws`),
  ///     silently retire the old socket (no `peer_left`, no spurious push,
  ///     broadcast `peer_updated` instead of `peer_joined`).
  /// - "clearPendingOnLeave": clear `pendingSignalsRef` on peer leave / zone exit
  ///     and tag offers with an offer epoch so stale offers are never replayed.
  /// - "recoverMediaWedge": re-trigger negotiation on polite reconnect or after
  ///     `applySignal` error instead of leaving initiator/polite permanently wedged.
  /// - "dedupDesktopPush": share a deterministic event tag across `useRoom.ts`
  ///     and `worker.ts`/`sw.js` (or suppress local notification when subscribed
  ///     to Web Push) so a backgrounded tab never shows two notifications.
  pure val ALL_FIXES: Set[str] = Set(
    "flushAvatarBeforeNearby",
    "serverGateSignal",
    "silentTakeover",
    "clearPendingOnLeave",
    "recoverMediaWedge",
    "dedupDesktopPush"
  )
}

module orbitProtocol {
  const PEERS: Set[str]
  const FIXES: Set[str]

  // Three representative acoustic zones (open lounge, private Focus Pod,
  // private Meeting Room) — symmetry-reduced from `src/model.ts`.
  pure val ZONES: Set[str] = Set("lounge", "pod0", "meeting")

  pure def canHear(z1: str, z2: str): bool = z1 == z2

  // Deterministic initiator tie-breaker matching `src/useMedia.ts:351`:
  // `const initiator = localRef.current.id < peerId;`
  pure def isInitiator(a: str, b: str): bool =
    (a == "alice" and b != "alice") or (a == "bob" and b == "carol")

  pure def hasFix(name: str): bool = FIXES.contains(name)

  // ---------------------------------------------------------------------------
  // Types
  // ---------------------------------------------------------------------------

  type SocketSession = {
    owner: str,        // "" until `hello` arrives
    zone: str,         // last avatar zone received by OfficeRoom
    epoch: int         // client connection epoch
  }

  type ClientState = {
    wsStatus: str,     // "offline" | "live"
    sock: int,         // 0 when offline, >0 when connected
    connEpoch: int,    // increments on every new WebSocket connection
    localZone: str,    // avatar's true local zone in UI
    avatarDirty: bool, // true during useRoom.ts 65ms avatar throttle window
    rtcReady: bool,    // true once /rtc-config finishes
    backgrounded: bool,
    pushSubscribed: bool,
    knownPeers: Set[str]
  }

  // Per-directed-pair (local -> remote) WebRTC state in `src/useMedia.ts`.
  type PairMedia = {
    // "none" | "connecting" | "offer_sent" | "connected" | "error_closed"
    state: str,
    offerEpoch: int,       // epoch of the offer sent/accepted
    pendingOfferEpoch: int // 0 = empty; >0 = queued offer in pendingSignalsRef
  }

  // Recorded protocol observations for safety invariants & trace inspection.
  type ChatDelivery = {
    eventId: int,
    sender: str,
    receiver: str,
    senderLocalZoneAtSend: str,
    receiverLocalZoneAtRecv: str
  }

  type SignalRelay = {
    fromPeer: str,
    toPeer: str,
    fromServerZone: str,
    toServerZone: str
  }

  type PushEvent = {
    eventId: int,
    target: str,
    kind: str,     // "join" | "chat"
    source: str,   // "webpush" | "local"
    tag: str,
    wasReconnect: bool
  }

  type ActionRecord = {
    kind: str,
    actor: str,
    target: str,
    detail: str
  }

  // ---------------------------------------------------------------------------
  // State variables
  // ---------------------------------------------------------------------------

  // OfficeRoom Durable Object state (`src/worker.ts`)
  var nextSock: int
  var nextEventId: int
  var sessions: int -> SocketSession       // this.sessions
  var peersById: str -> int                // this.peersById (0 = absent)
  var roomMessages: int                    // count of in-memory room messages
  var hibernatedCount: int

  // Client state (`src/useRoom.ts`, `src/useMedia.ts`, `public/sw.js`)
  var clients: str -> ClientState
  var media: (str, str) -> PairMedia       // (local, remote) -> PairMedia

  // In-flight offers from initiator -> polite (relayed via OfficeRoom)
  var wireOffers: Set[{ fromPeer: str, toPeer: str, epoch: int }]

  // Verification logs (checked by invariants)
  var nearbyDeliveries: Set[ChatDelivery]
  var signalRelays: Set[SignalRelay]
  var pushEvents: Set[PushEvent]
  var staleOfferApplied: bool

  // Last action taken (for readable ITF traces and replay)
  var act: ActionRecord

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------

  pure val initClient: ClientState = {
    wsStatus: "offline",
    sock: 0,
    connEpoch: 0,
    localZone: "lounge",
    avatarDirty: false,
    rtcReady: false,
    backgrounded: false,
    pushSubscribed: true,
    knownPeers: Set()
  }

  pure val initMedia: PairMedia = {
    state: "none",
    offerEpoch: 0,
    pendingOfferEpoch: 0
  }

  def allPairs: Set[(str, str)] =
    tuples(PEERS, PEERS).filter(pair => pair._1 != pair._2)

  def serverHasPeer(p: str): bool = peersById.get(p) != 0

  def serverZoneOf(p: str): str =
    if (serverHasPeer(p)) sessions.get(peersById.get(p)).zone else ""

  // ---------------------------------------------------------------------------
  // Initial state
  // ---------------------------------------------------------------------------

  action init = all {
    nextSock' = 1,
    nextEventId' = 1,
    sessions' = Map(),
    peersById' = PEERS.mapBy(_ => 0),
    roomMessages' = 0,
    hibernatedCount' = 0,
    clients' = PEERS.mapBy(_ => initClient),
    media' = allPairs.mapBy(_ => initMedia),
    wireOffers' = Set(),
    nearbyDeliveries' = Set(),
    signalRelays' = Set(),
    pushEvents' = Set(),
    staleOfferApplied' = false,
    act' = { kind: "init", actor: "", target: "", detail: "" }
  }

  // ---------------------------------------------------------------------------
  // Actions: Connection, Reconnect, Duplicate Takeover, DO Hibernation
  // ---------------------------------------------------------------------------

  /// Client opens a WebSocket, sends `hello`, and OfficeRoom runs `upsertAvatar`.
  /// Models both initial join AND duplicate-session reconnect (where old socket
  /// has not yet fired `webSocketClose` on OfficeRoom).
  action connectAndHello(p: str): bool = {
    val c = clients.get(p)
    val sNew = nextSock
    val newEpoch = c.connEpoch + 1
    val oldSock = peersById.get(p)
    val isTakeover = oldSock != 0
    val eid = nextEventId
    val sessionsAfterEvict =
      if (isTakeover) sessions.keys().exclude(Set(oldSock)).mapBy(k => sessions.get(k))
      else sessions
    val nextSessions = sessionsAfterEvict.put(sNew, { owner: p, zone: c.localZone, epoch: newEpoch })
    val nextPeersById = peersById.put(p, sNew)
    val livePeersOnServer = PEERS.filter(q => nextPeersById.get(q) != 0)

    // Broadcast to other live clients:
    // - As-built (`worker.ts:710-734`): takeover calls `dropSession(existingWs)`
    //   which sends `peer_left`, then `wasKnown` is false so it sends `peer_joined`
    //   and fires Web Push (`wasReconnect = true`).
    // - Repaired ("silentTakeover"): takeover skips `peer_left`, sends `peer_updated`,
    //   and skips Web Push.
    val nextClients = PEERS.mapBy(q =>
      if (q == p) {
        { ...c, wsStatus: "live", sock: sNew, connEpoch: newEpoch, avatarDirty: false,
          knownPeers: livePeersOnServer.exclude(Set(p)) }
      } else {
        val cq = clients.get(q)
        if (cq.wsStatus == "live")
          { ...cq, knownPeers: cq.knownPeers.union(Set(p)) }
        else
          cq
      }
    )

    // Push notifications emitted on join (to backgrounded / subscribed peers != p)
    val shouldPushJoin = not(isTakeover and hasFix("silentTakeover"))
    val webPushes =
      if (shouldPushJoin)
        PEERS.filter(q => q != p and clients.get(q).pushSubscribed and clients.get(q).backgrounded)
             .map(q => {
               eventId: eid, target: q, kind: "join", source: "webpush",
               tag: if (hasFix("dedupDesktopPush")) "join-shared" else "join-server-ts",
               wasReconnect: isTakeover
             })
      else Set()

    // `useRoom.ts:136-144` ALSO calls `showDesktopNotification` locally when backgrounded!
    val localPushes =
      if (shouldPushJoin)
        PEERS.filter(q => q != p and clients.get(q).wsStatus == "live" and clients.get(q).backgrounded)
             .map(q => {
               eventId: eid, target: q, kind: "join", source: "local",
               tag: if (hasFix("dedupDesktopPush")) "join-shared" else "join-client-ts",
               wasReconnect: isTakeover
             })
      else Set()

    // Media reset on p's own reconnect; and if repaired, initiator resets too on polite reconnect
    val nextMedia = allPairs.mapBy(pair => {
      val m = media.get(pair)
      if (pair._1 == p) {
        // Reconnecting client closed its old PCs (`ws.onclose` -> `setPeers([])` -> `closePeer`)
        { state: "none", offerEpoch: 0,
          pendingOfferEpoch: if (hasFix("clearPendingOnLeave")) 0 else m.pendingOfferEpoch }
      } else if (pair._2 == p and hasFix("recoverMediaWedge") and isTakeover) {
        // Repaired: remote peer sees takeover epoch bump and renegotiates cleanly
        { state: "none", offerEpoch: 0, pendingOfferEpoch: 0 }
      } else {
        m
      }
    })

    all {
      // Allow connecting when offline OR reconnecting over a half-open old socket
      (c.wsStatus == "offline" or c.wsStatus == "live"),
      nextSock <= 8,
      nextSock' = nextSock + 1,
      nextEventId' = nextEventId + 1,
      sessions' = nextSessions,
      peersById' = nextPeersById,
      clients' = nextClients,
      media' = nextMedia,
      pushEvents' = pushEvents.union(webPushes).union(localPushes),
      roomMessages' = roomMessages,
      hibernatedCount' = hibernatedCount,
      wireOffers' = wireOffers,
      nearbyDeliveries' = nearbyDeliveries,
      signalRelays' = signalRelays,
      staleOfferApplied' = staleOfferApplied,
      act' = { kind: if (isTakeover) "reconnectTakeover" else "connectAndHello",
               actor: p, target: "", detail: c.localZone }
    }
  }

  /// Client's local WebSocket closes (`useRoom.ts:237-244`), setting `peers = []`
  /// and closing its local RTCPeerConnections, BEFORE OfficeRoom necessarily
  /// sees `webSocketClose` (models half-open mobile / network drop).
  action clientSocketDrop(p: str): bool = {
    val c = clients.get(p)
    all {
      c.wsStatus == "live",
      clients' = clients.put(p, { ...c, wsStatus: "offline", sock: 0, knownPeers: Set() }),
      media' = allPairs.mapBy(pair =>
        if (pair._1 == p) {
          // Local client closes all its own PCs on `setPeers([])`
          { state: "none", offerEpoch: 0, pendingOfferEpoch: 0 }
        } else {
          media.get(pair)
        }
      ),
      nextSock' = nextSock,
      nextEventId' = nextEventId,
      sessions' = sessions,
      peersById' = peersById,
      roomMessages' = roomMessages,
      hibernatedCount' = hibernatedCount,
      wireOffers' = wireOffers,
      nearbyDeliveries' = nearbyDeliveries,
      signalRelays' = signalRelays,
      pushEvents' = pushEvents,
      staleOfferApplied' = staleOfferApplied,
      act' = { kind: "clientSocketDrop", actor: p, target: "", detail: "half-open" }
    }
  }

  /// OfficeRoom receives `webSocketClose` / `webSocketError` and runs `dropSession(ws)`.
  action serverDropSocket(s: int): bool = all {
    sessions.keys().contains(s),
    val sess = sessions.get(s)
    val owner = sess.owner
    val nextSessions = sessions.keys().exclude(Set(s)).mapBy(k => sessions.get(k))
    val nextPeersById =
      if (owner != "" and peersById.get(owner) == s) peersById.put(owner, 0)
      else peersById
    all {
      sessions' = nextSessions,
      peersById' = nextPeersById,
      clients' = PEERS.mapBy(q => {
        val cq = clients.get(q)
        if (q == owner and cq.sock == s) {
          { ...cq, wsStatus: "offline", sock: 0, knownPeers: Set() }
        } else if (owner != "" and cq.wsStatus == "live") {
          { ...cq, knownPeers: cq.knownPeers.exclude(Set(owner)) }
        } else {
          cq
        }
      }),
      media' = allPairs.mapBy(pair => {
        val m = media.get(pair)
        if (pair._1 == owner and clients.get(owner).sock == s) {
          { state: "none", offerEpoch: 0, pendingOfferEpoch: 0 }
        } else if (pair._2 == owner) {
          // Remote peer saw `peer_left(owner)`:
          // As-built (`useMedia.ts:265`): `pendingSignalsRef.delete(owner)` ONLY
          // runs inside `closePeer(owner)` when a PeerState existed!
          val hadPc = m.state != "none"
          val clearPending = hadPc or hasFix("clearPendingOnLeave")
          { state: "none", offerEpoch: 0,
            pendingOfferEpoch: if (clearPending) 0 else m.pendingOfferEpoch }
        } else {
          m
        }
      }),
      nextSock' = nextSock,
      nextEventId' = nextEventId,
      roomMessages' = roomMessages,
      hibernatedCount' = hibernatedCount,
      wireOffers' = wireOffers,
      nearbyDeliveries' = nearbyDeliveries,
      signalRelays' = signalRelays,
      pushEvents' = pushEvents,
      staleOfferApplied' = staleOfferApplied,
      act' = { kind: "serverDropSocket", actor: owner, target: "", detail: "close" }
    }
  }

  /// Durable Object hibernates and rehydrates from `getWebSockets()` attachments
  /// (`src/worker.ts:260-275`). In-memory `messages` and `reactions` are lost,
  /// while `sessions` & `peersById` rebuild from serialized attachments.
  action doHibernate: bool = all {
    hibernatedCount < 2,
    hibernatedCount' = hibernatedCount + 1,
    roomMessages' = 0,
    peersById' = PEERS.mapBy(p => {
      val owned = sessions.keys().filter(s => sessions.get(s).owner == p)
      if (owned.size() > 0) owned.fold(0, (acc, s) => if (s > acc) s else acc)
      else 0
    }),
    nextSock' = nextSock,
    nextEventId' = nextEventId,
    sessions' = sessions,
    clients' = clients,
    media' = media,
    wireOffers' = wireOffers,
    nearbyDeliveries' = nearbyDeliveries,
    signalRelays' = signalRelays,
    pushEvents' = pushEvents,
    staleOfferApplied' = staleOfferApplied,
    act' = { kind: "doHibernate", actor: "OfficeRoom", target: "", detail: "rehydrate" }
  }

  // ---------------------------------------------------------------------------
  // Actions: Movement, 65ms Avatar Throttle, Background/Foreground, /rtc-config
  // ---------------------------------------------------------------------------

  /// Client moves locally to another acoustic zone.
  /// `useRoom.ts:365-374` throttles sending `{ type: 'avatar' }` by 65ms,
  /// so `avatarDirty` becomes true until `flushAvatarUpdate` fires!
  action moveLocal(p: str, z: str): bool = {
    val c = clients.get(p)
    all {
      c.localZone != z,
      clients' = clients.put(p, { ...c, localZone: z, avatarDirty: c.wsStatus == "live" }),
      // `useMedia.ts:755-776` reacts immediately to local movement (closes out-of-range PCs)
      media' = allPairs.mapBy(pair =>
        if (pair._1 == p and not(canHear(z, serverZoneOf(pair._2)))) {
          { state: "none", offerEpoch: 0, pendingOfferEpoch: 0 }
        } else {
          media.get(pair)
        }
      ),
      nextSock' = nextSock,
      nextEventId' = nextEventId,
      sessions' = sessions,
      peersById' = peersById,
      roomMessages' = roomMessages,
      hibernatedCount' = hibernatedCount,
      wireOffers' = wireOffers,
      nearbyDeliveries' = nearbyDeliveries,
      signalRelays' = signalRelays,
      pushEvents' = pushEvents,
      staleOfferApplied' = staleOfferApplied,
      act' = { kind: "moveLocal", actor: p, target: "", detail: z }
    }
  }

  /// The 65ms throttle timer in `useRoom.ts:372` fires and delivers `{ type: 'avatar' }`
  /// to OfficeRoom, updating the server-side zone for `p`.
  action flushAvatarUpdate(p: str): bool = {
    val c = clients.get(p)
    all {
      c.wsStatus == "live",
      c.avatarDirty,
      sessions.keys().contains(c.sock),
      val s = sessions.get(c.sock)
      all {
        sessions' = sessions.put(c.sock, { ...s, zone: c.localZone }),
        clients' = clients.put(p, { ...c, avatarDirty: false }),
        nextSock' = nextSock,
        nextEventId' = nextEventId,
        peersById' = peersById,
        roomMessages' = roomMessages,
        hibernatedCount' = hibernatedCount,
        media' = media,
        wireOffers' = wireOffers,
        nearbyDeliveries' = nearbyDeliveries,
        signalRelays' = signalRelays,
        pushEvents' = pushEvents,
        staleOfferApplied' = staleOfferApplied,
        act' = { kind: "flushAvatarUpdate", actor: p, target: "", detail: c.localZone }
      }
    }
  }

  /// Client finishes `/rtc-config` fetch (`useMedia.ts:179`).
  action finishRtcConfig(p: str): bool = {
    val c = clients.get(p)
    all {
      not(c.rtcReady),
      clients' = clients.put(p, { ...c, rtcReady: true }),
      nextSock' = nextSock,
      nextEventId' = nextEventId,
      sessions' = sessions,
      peersById' = peersById,
      roomMessages' = roomMessages,
      hibernatedCount' = hibernatedCount,
      media' = media,
      wireOffers' = wireOffers,
      nearbyDeliveries' = nearbyDeliveries,
      signalRelays' = signalRelays,
      pushEvents' = pushEvents,
      staleOfferApplied' = staleOfferApplied,
      act' = { kind: "finishRtcConfig", actor: p, target: "", detail: "ready" }
    }
  }

  /// Client tab moves to background or foreground.
  action toggleBackground(p: str): bool = {
    val c = clients.get(p)
    all {
      clients' = clients.put(p, { ...c, backgrounded: not(c.backgrounded) }),
      nextSock' = nextSock,
      nextEventId' = nextEventId,
      sessions' = sessions,
      peersById' = peersById,
      roomMessages' = roomMessages,
      hibernatedCount' = hibernatedCount,
      media' = media,
      wireOffers' = wireOffers,
      nearbyDeliveries' = nearbyDeliveries,
      signalRelays' = signalRelays,
      pushEvents' = pushEvents,
      staleOfferApplied' = staleOfferApplied,
      act' = { kind: "toggleBackground", actor: p, target: "",
               detail: if (c.backgrounded) "foreground" else "background" }
    }
  }

  // ---------------------------------------------------------------------------
  // Actions: Nearby Chat & Room Chat
  // ---------------------------------------------------------------------------

  /// Client sends a `nearby` chat message (`useRoom.ts:380` -> `worker.ts:822-829`).
  /// As-built: does NOT flush pending throttled avatar update first, so OfficeRoom
  /// evaluates `signal(from, target)` using stale server-side zones!
  action sendNearbyChat(p: str): bool = {
    val c = clients.get(p)
    all {
      c.wsStatus == "live",
      sessions.keys().contains(c.sock),
      val eid = nextEventId
      val s = sessions.get(c.sock)
      val effectiveSenderServerZone =
        if (hasFix("flushAvatarBeforeNearby")) c.localZone else s.zone
      val nextSessions =
        if (hasFix("flushAvatarBeforeNearby"))
          sessions.put(c.sock, { ...s, zone: c.localZone })
        else sessions
      val nextClients =
        if (hasFix("flushAvatarBeforeNearby"))
          clients.put(p, { ...c, avatarDirty: false })
        else clients
      val recipients = PEERS.filter(q => {
        val cq = nextClients.get(q)
        val sq = peersById.get(q)
        q != p and cq.wsStatus == "live" and sq != 0 and
          canHear(effectiveSenderServerZone, nextSessions.get(sq).zone) and
          // Repaired receiver also verifies its own current local acoustic zone
          (not(hasFix("flushAvatarBeforeNearby")) or canHear(c.localZone, cq.localZone))
      })
      val deliveries = recipients.map(q => {
        eventId: eid,
        sender: p,
        receiver: q,
        senderLocalZoneAtSend: c.localZone,
        receiverLocalZoneAtRecv: nextClients.get(q).localZone
      })
      all {
        nextEventId' = nextEventId + 1,
        sessions' = nextSessions,
        clients' = nextClients,
        nearbyDeliveries' = nearbyDeliveries.union(deliveries),
        nextSock' = nextSock,
        peersById' = peersById,
        roomMessages' = roomMessages,
        hibernatedCount' = hibernatedCount,
        media' = media,
        wireOffers' = wireOffers,
        signalRelays' = signalRelays,
        pushEvents' = pushEvents,
        staleOfferApplied' = staleOfferApplied,
        act' = { kind: "sendNearbyChat", actor: p, target: "", detail: c.localZone }
      }
    }
  }

  /// Client sends a `room` broadcast chat message (`worker.ts:803-820`).
  action sendRoomChat(p: str): bool = {
    val c = clients.get(p)
    val eid = nextEventId
    val webPushes =
      PEERS.filter(q => q != p and clients.get(q).pushSubscribed and clients.get(q).backgrounded)
           .map(q => {
             eventId: eid, target: q, kind: "chat", source: "webpush",
             tag: if (hasFix("dedupDesktopPush")) "chat-shared" else "chat-server-ts",
             wasReconnect: false
           })
    val localPushes =
      PEERS.filter(q => q != p and clients.get(q).wsStatus == "live" and clients.get(q).backgrounded)
           .map(q => {
             eventId: eid, target: q, kind: "chat", source: "local",
             tag: if (hasFix("dedupDesktopPush")) "chat-shared" else "chat-client-ts",
             wasReconnect: false
           })
    all {
      c.wsStatus == "live",
      sessions.keys().contains(c.sock),
      nextEventId' = nextEventId + 1,
      roomMessages' = if (roomMessages < 100) roomMessages + 1 else 100,
      hibernatedCount' = hibernatedCount,
      pushEvents' = pushEvents.union(webPushes).union(localPushes),
      nextSock' = nextSock,
      sessions' = sessions,
      peersById' = peersById,
      clients' = clients,
      media' = media,
      wireOffers' = wireOffers,
      nearbyDeliveries' = nearbyDeliveries,
      signalRelays' = signalRelays,
      staleOfferApplied' = staleOfferApplied,
      act' = { kind: "sendRoomChat", actor: p, target: "", detail: "room" }
    }
  }

  // ---------------------------------------------------------------------------
  // Actions: WebRTC Proximity Negotiation (`src/useMedia.ts` + `worker.ts:850`)
  // ---------------------------------------------------------------------------

  /// Initiator sees remote peer in range locally (`signal(local, peer) > 0`),
  /// creates RTCPeerConnection, and sends an offer through `OfficeRoom.handleSignal`.
  action initiatorSendOffer(a: str, b: str): bool = {
    val ca = clients.get(a)
    val cb = clients.get(b)
    val ma = media.get((a, b))
    val srvZa = serverZoneOf(a)
    val srvZb = serverZoneOf(b)
    val serverAllows =
      serverHasPeer(a) and serverHasPeer(b) and
      (not(hasFix("serverGateSignal")) or canHear(srvZa, srvZb))
    all {
      a != b,
      isInitiator(a, b),
      ca.wsStatus == "live",
      ca.rtcReady,
      ca.knownPeers.contains(b),
      // Initiator uses its local zone vs last known server zone of b
      canHear(ca.localZone, srvZb),
      ma.state == "none",
      media' = media.put((a, b), { ...ma, state: "offer_sent", offerEpoch: ca.connEpoch }),
      wireOffers' =
        if (serverAllows)
          wireOffers.union(Set({ fromPeer: a, toPeer: b, epoch: ca.connEpoch }))
        else
          wireOffers,
      signalRelays' =
        if (serverAllows)
          signalRelays.union(Set({
            fromPeer: a, toPeer: b,
            fromServerZone: srvZa, toServerZone: srvZb
          }))
        else
          signalRelays,
      nextSock' = nextSock,
      nextEventId' = nextEventId,
      sessions' = sessions,
      peersById' = peersById,
      roomMessages' = roomMessages,
      hibernatedCount' = hibernatedCount,
      clients' = clients,
      nearbyDeliveries' = nearbyDeliveries,
      pushEvents' = pushEvents,
      staleOfferApplied' = staleOfferApplied,
      act' = { kind: "initiatorSendOffer", actor: a, target: b, detail: ca.localZone }
    }
  }

  /// Polite peer receives an in-flight offer (`src/useMedia.ts:485-515`):
  /// - If `!rtcReady` or `signal(local, from) <= 0`, queues it in `pendingSignalsRef`.
  /// - Otherwise creates/reuses PC, applies offer, sends answer -> both connected!
  action politeReceiveOffer(b: str, a: str, offerEp: int): bool = {
    val cb = clients.get(b)
    val mb = media.get((b, a))
    val ma = media.get((a, b))
    val srvZa = serverZoneOf(a)
    val offerMsg = { fromPeer: a, toPeer: b, epoch: offerEp }
    val inRangeAtPolite = cb.knownPeers.contains(a) and canHear(cb.localZone, srvZa)
    val canApplyNow = cb.rtcReady and inRangeAtPolite
    val isStale = offerEp < clients.get(a).connEpoch
    all {
      wireOffers.contains(offerMsg),
      cb.wsStatus == "live",
      wireOffers' = wireOffers.exclude(Set(offerMsg)),
      if (hasFix("clearPendingOnLeave") and isStale) all {
        // Repaired: reject stale in-flight offer carrying an older session epoch
        media' = media,
        staleOfferApplied' = staleOfferApplied
      } else if (canApplyNow) all {
        media' = media
          .put((b, a), { state: "connected", offerEpoch: offerEp, pendingOfferEpoch: 0 })
          .put((a, b), if (ma.state == "offer_sent" and ma.offerEpoch == offerEp)
                         { ...ma, state: "connected" }
                       else ma),
        staleOfferApplied' = (staleOfferApplied or isStale)
      } else all {
        // Queued in `pendingSignalsRef` (`useMedia.ts:494-510`)
        media' = media.put((b, a), { ...mb, pendingOfferEpoch: offerEp }),
        staleOfferApplied' = staleOfferApplied
      },
      nextSock' = nextSock,
      nextEventId' = nextEventId,
      sessions' = sessions,
      peersById' = peersById,
      roomMessages' = roomMessages,
      hibernatedCount' = hibernatedCount,
      clients' = clients,
      nearbyDeliveries' = nearbyDeliveries,
      signalRelays' = signalRelays,
      pushEvents' = pushEvents,
      act' = { kind: "politeReceiveOffer", actor: b, target: a,
               detail: if (canApplyNow) "applied" else "queued" }
    }
  }

  /// Polite peer enters range / becomes rtcReady and drains `pendingSignalsRef`
  /// (`src/useMedia.ts:469-478`).
  action politeDrainPendingOffer(b: str, a: str): bool = {
    val cb = clients.get(b)
    val mb = media.get((b, a))
    val ma = media.get((a, b))
    val srvZa = serverZoneOf(a)
    val ep = mb.pendingOfferEpoch
    val isStale = ep < clients.get(a).connEpoch
    all {
      a != b,
      not(isInitiator(b, a)),
      cb.wsStatus == "live",
      cb.rtcReady,
      cb.knownPeers.contains(a),
      canHear(cb.localZone, srvZa),
      ep > 0,
      if (hasFix("clearPendingOnLeave") and isStale) all {
        // Repaired: drop stale offer from an earlier session epoch
        media' = media.put((b, a), { ...mb, pendingOfferEpoch: 0 }),
        staleOfferApplied' = staleOfferApplied
      } else all {
        media' = media
          .put((b, a), { state: "connected", offerEpoch: ep, pendingOfferEpoch: 0 })
          .put((a, b), if (ma.state == "offer_sent" and ma.offerEpoch == ep)
                         { ...ma, state: "connected" }
                       else ma),
        staleOfferApplied' = (staleOfferApplied or isStale)
      },
      nextSock' = nextSock,
      nextEventId' = nextEventId,
      sessions' = sessions,
      peersById' = peersById,
      roomMessages' = roomMessages,
      hibernatedCount' = hibernatedCount,
      clients' = clients,
      wireOffers' = wireOffers,
      nearbyDeliveries' = nearbyDeliveries,
      signalRelays' = signalRelays,
      pushEvents' = pushEvents,
      act' = { kind: "politeDrainPendingOffer", actor: b, target: a, detail: "drain" }
    }
  }

  /// `applySignal` throws (e.g., concurrent `setRemoteDescription` race) and hits
  /// `catch { closePeer(from); }` (`src/useMedia.ts:338-340`).
  /// As-built: closes PC without changing `[local, peers, rtcReady]`, wedging media!
  /// Repaired: schedules renegotiation (returns to `"none"` and resets initiator).
  action mediaApplyError(p: str, q: str): bool = {
    val mp = media.get((p, q))
    all {
      p != q,
      clients.get(p).wsStatus == "live",
      mp.state == "offer_sent" or mp.state == "connected",
      if (hasFix("recoverMediaWedge")) {
        media' = media
          .put((p, q), { state: "none", offerEpoch: 0, pendingOfferEpoch: 0 })
          .put((q, p), { state: "none", offerEpoch: 0, pendingOfferEpoch: 0 })
      } else {
        media' = media.put((p, q), { state: "error_closed", offerEpoch: 0, pendingOfferEpoch: 0 })
      },
      nextSock' = nextSock,
      nextEventId' = nextEventId,
      sessions' = sessions,
      peersById' = peersById,
      roomMessages' = roomMessages,
      hibernatedCount' = hibernatedCount,
      clients' = clients,
      wireOffers' = wireOffers,
      nearbyDeliveries' = nearbyDeliveries,
      signalRelays' = signalRelays,
      pushEvents' = pushEvents,
      staleOfferApplied' = staleOfferApplied,
      act' = { kind: "mediaApplyError", actor: p, target: q, detail: "closePeer" }
    }
  }

  // ---------------------------------------------------------------------------
  // Next-state relation
  // ---------------------------------------------------------------------------

  action step = {
    nondet p = PEERS.oneOf()
    nondet q = PEERS.oneOf()
    nondet z = ZONES.oneOf()
    any {
      connectAndHello(p),
      clientSocketDrop(p),
      all {
        sessions.keys().size() > 0,
        nondet s = sessions.keys().oneOf()
        serverDropSocket(s)
      },
      doHibernate,
      moveLocal(p, z),
      flushAvatarUpdate(p),
      finishRtcConfig(p),
      toggleBackground(p),
      sendNearbyChat(p),
      sendRoomChat(p),
      initiatorSendOffer(p, q),
      all {
        wireOffers.size() > 0,
        nondet o = wireOffers.oneOf()
        politeReceiveOffer(o.toPeer, o.fromPeer, o.epoch)
      },
      politeDrainPendingOffer(p, q),
      mediaApplyError(p, q)
    }
  }

  // ---------------------------------------------------------------------------
  // Safety Invariants
  // ---------------------------------------------------------------------------

  /// 1. Cross-checks Lean's `BijectionInv` across all async interleavings & hibernation.
  val roomSessionBijection: bool =
    sessions.keys().forall(s => {
      val owner = sessions.get(s).owner
      owner == "" or peersById.get(owner) == s
    }) and
    PEERS.forall(p => {
      val s = peersById.get(p)
      s == 0 or (sessions.keys().contains(s) and sessions.get(s).owner == p)
    })

  /// 2. Acoustic privacy for `nearby` chat: a receiver NEVER gets a nearby message
  ///    from a sender who was in a different acoustic zone when sending.
  val noNearbyChatAcousticLeak: bool =
    nearbyDeliveries.forall(d =>
      canHear(d.senderLocalZoneAtSend, d.receiverLocalZoneAtRecv)
    )

  /// 3. Acoustic privacy for WebRTC signaling: `OfficeRoom.handleSignal` NEVER
  ///    relays an offer/ICE frame across different acoustic zones.
  val noCrossZoneWebRtcSignal: bool =
    signalRelays.forall(r => canHear(r.fromServerZone, r.toServerZone))

  /// 4. Duplicate-session reconnect takeover NEVER fires a spurious "entered room" push.
  val noSpuriousReconnectPush: bool =
    pushEvents.forall(e => not(e.wasReconnect))

  /// 5. A backgrounded tab subscribed to Web Push NEVER receives two distinct-tag
  ///    desktop notifications for the exact same join/chat event.
  val noDoubleDesktopNotification: bool =
    pushEvents.forall(e1 =>
      pushEvents.forall(e2 =>
        (e1.eventId == e2.eventId and e1.target == e2.target and e1.source != e2.source)
          implies e1.tag == e2.tag
      )
    )

  /// 6. No stale `pendingSignalsRef` offer from a prior session epoch is ever applied.
  val noStaleOfferReplay: bool = not(staleOfferApplied)

  /// 7. No permanent WebRTC media wedge:
  ///    (a) No pair sits in `error_closed` with no recovery path.
  ///    (b) No live initiator/polite pair has initiator stuck in `offer_sent`/`connected`
  ///        while polite already reset to `none` after a reconnect takeover with no
  ///        offer in flight.
  val noPermanentMediaWedge: bool =
    allPairs.forall(pair => {
      val a = pair._1
      val b = pair._2
      val ma = media.get((a, b))
      val mb = media.get((b, a))
      val ca = clients.get(a)
      val cb = clients.get(b)
      val bothLiveInRange =
        ca.wsStatus == "live" and cb.wsStatus == "live" and
        ca.rtcReady and cb.rtcReady and
        ca.knownPeers.contains(b) and cb.knownPeers.contains(a) and
        canHear(ca.localZone, cb.localZone) and
        not(ca.avatarDirty) and not(cb.avatarDirty)
      val offerInFlight = wireOffers.exists(o => o.fromPeer == a and o.toPeer == b)
      val stuckAsymmetric =
        isInitiator(a, b) and bothLiveInRange and
        (ma.state == "connected" or ma.state == "offer_sent") and
        mb.state == "none" and mb.pendingOfferEpoch == 0 and not(offerInFlight)
      ma.state != "error_closed" and not(stuckAsymmetric)
    })

  val allSafety: bool =
    roomSessionBijection and
    noNearbyChatAcousticLeak and
    noCrossZoneWebRtcSignal and
    noSpuriousReconnectPush and
    noDoubleDesktopNotification and
    noStaleOfferReplay and
    noPermanentMediaWedge
}

/// Models Orbit `a40b114` as currently deployed on `edit-staging.dev`.
module orbitAsBuilt {
  import orbitProtocol(PEERS = Set("alice", "bob"), FIXES = Set()).*
}

/// Models Orbit with all 6 protocol fixes applied.
module orbitRepaired {
  import orbitFixes.*
  import orbitProtocol(PEERS = Set("alice", "bob"), FIXES = ALL_FIXES).*
}
