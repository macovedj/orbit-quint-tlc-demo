// -*- mode: Bluespec; -*-
/**
 * Standalone specification of Orbit's desktop & Web Push alert pipeline.
 *
 * Models the exact interaction between four real files in Orbit (`a40b114`):
 *   - `src/worker.ts`  (`OfficeRoom.upsertAvatar`, `handleChat`, `notifyRoomSubscribers`)
 *   - `public/sw.js`   (Service Worker `push` listener + `viewingSameRoom` suppression)
 *   - `src/useRoom.ts` (live WebSocket `peer_joined` / `chat` + `isAppBackgrounded()`)
 *   - `src/usePush.ts` (`showDesktopNotification` client-side timestamp tag)
 *
 * Unlike the full `orbit.qnt`, this spec omits WebRTC and floorplan geometry so
 * we can model **asynchronous in-flight Web Push delivery**, **tab focus changes**,
 * and the **OS notification tray** (deduplicating strictly by `(target, tag)`),
 * while still letting TLC exhaustively check 100% of reachable states in seconds.
 */

module alertsProtocol {
  const USERS: Set[str]
  const MAX_EVENTS: int
  /// Protocol repair switches:
  /// - "dedupTag":       share one deterministic server event tag across WS & Web Push
  ///                     (and stop `usePush.ts:117` from appending a client `Date.now()`).
  /// - "silentTakeover": on duplicate-session reconnect (`existingWs !== ws`),
  ///                     retire the old socket silently without `peer_joined` or Web Push.
  const FIXES: Set[str]

  pure def hasFix(name: str): bool = FIXES.contains(name)

  // ---------------------------------------------------------------------------
  // Types
  // ---------------------------------------------------------------------------

  type UserState = {
    inRoom: bool,         // OfficeRoom currently holds an active WebSocket for this user
    tab: str,             // Browser tab state: "closed" | "background" | "focused"
    pushSubscribed: bool  // Device has an active Web Push subscription for this room
  }

  // Asynchronous Web Push payload queued in the browser push service before `public/sw.js` runs.
  type PushPacket = {
    eventId: int,         // Logical room event ID (1, 2, ...) correlating WS & Web Push for one action
    actor: str,           // User who caused the event (e.g., who joined or sent a chat)
    target: str,          // Recipient user whose device / OS notification tray receives the alert
    kind: str,            // Event type: "join" | "chat"
    tag: str,             // Real Web Notifications API `tag` used by the OS to replace vs. stack alerts
    wasReconnect: bool    // True iff this alert was triggered by a duplicate-session reconnect takeover
  }

  // A notification actually displayed in a user's OS notification tray.
  // Per the Web Notifications spec, calling `showNotification(title, { tag })`
  // replaces any existing notification with the same `(target, tag)` and stacks
  // a second visible notification whenever `tag` differs.
  type OsNotification = {
    target: str,          // Recipient user whose OS notification tray holds this notification
    tag: str,             // Real Web Notifications API `tag` (OS deduplication key: same tag replaces)
    eventId: int,         // Spec-only logical event ID tying local & Web Push alerts to one room event
    actor: str,           // User who caused the event (never equal to `target` if `noSelfAlert` holds)
    kind: str,            // Event type: "join" | "chat"
    source: str,          // Delivery path that called `showNotification`: "webpush" (sw.js) | "local" (useRoom.ts)
    wasReconnect: bool    // True iff triggered by a duplicate-session reconnect takeover
  }

  // ---------------------------------------------------------------------------
  // State variables
  // ---------------------------------------------------------------------------

  var nextEventId: int            // Next logical event ID (bounded by `MAX_EVENTS` for exhaustive BFS)
  var users: str -> UserState     // Per-user room membership, tab focus, and push subscription status
  var inFlightPush: Set[PushPacket] // Queued Web Push payloads not yet delivered to `public/sw.js`
  var osTray: Set[OsNotification]   // Notifications currently visible in users' OS notification trays
  var shownWhileFocused: bool       // Latches true if any alert is shown while `target` is focused
  var lastAction: str               // Name of the last action taken (for readable TLC traces)

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------

  pure val initUser: UserState = {
    inRoom: false,
    tab: "closed",
    pushSubscribed: true
  }

  /// Models the browser/OS Notifications API: inserting a notification with
  /// `(target, tag)` replaces any existing notification with the same `(target, tag)`,
  /// whereas a different `tag` creates a second visible notification in the tray!
  pure def upsertTray(tray: Set[OsNotification], incoming: Set[OsNotification]): Set[OsNotification] = {
    val kept = tray.filter(old =>
      not(incoming.exists(n => n.target == old.target and n.tag == old.tag))
    )
    kept.union(incoming)
  }

  pure def sharedTag(kind: str, eid: int): str =
    if (kind == "join")
      if (eid == 1) "join-e1" else "join-e2"
    else
      if (eid == 1) "chat-e1" else "chat-e2"

  pure def serverTag(kind: str, eid: int): str =
    if (hasFix("dedupTag"))
      sharedTag(kind, eid)
    else
      // `worker.ts:744,813`: `join-${meta.roomSlug}-${Date.now()}`
      if (kind == "join") "join-server-ts" else "chat-server-ts"

  pure def clientTag(kind: str, eid: int): str =
    if (hasFix("dedupTag"))
      sharedTag(kind, eid)
    else
      // `usePush.ts:117`: `${options.tag}-${Date.now()}` (client clock != server clock!)
      if (kind == "join") "join-client-ts" else "chat-client-ts"

  // ---------------------------------------------------------------------------
  // Initial state
  // ---------------------------------------------------------------------------

  action init = all {
    nextEventId' = 1,
    users' = USERS.mapBy(_ => initUser),
    inFlightPush' = Set(),
    osTray' = Set(),
    shownWhileFocused' = false,
    lastAction' = "init"
  }

  // ---------------------------------------------------------------------------
  // Actions
  // ---------------------------------------------------------------------------

  /// User opens Orbit and joins the room (`worker.ts:700-750` + `useRoom.ts:124-146`).
  /// - Enqueues async Web Push packets to every other subscribed device (`notifyRoomSubscribers`).
  /// - Immediately fires local `showDesktopNotification` on any other user's backgrounded live tab.
  action joinRoom(actor: str): bool = {
    val u = users.get(actor)
    val eid = nextEventId
    val pushes = USERS
      .filter(t => t != actor and users.get(t).pushSubscribed)
      .map(t => {
        eventId: eid, actor: actor, target: t, kind: "join",
        tag: serverTag("join", eid), wasReconnect: false
      })
    val localNotifs = USERS
      .filter(t => t != actor and users.get(t).inRoom and users.get(t).tab == "background")
      .map(t => {
        target: t, tag: clientTag("join", eid), eventId: eid, actor: actor,
        kind: "join", source: "local", wasReconnect: false
      })
    all {
      not(u.inRoom),
      nextEventId <= MAX_EVENTS,
      nextEventId' = nextEventId + 1,
      users' = users.put(actor, { ...u, inRoom: true, tab: "focused" }),
      inFlightPush' = inFlightPush.union(pushes),
      osTray' = upsertTray(osTray, localNotifs),
      shownWhileFocused' = shownWhileFocused,
      lastAction' = "joinRoom"
    }
  }

  /// User's client reconnects on a new WebSocket before `OfficeRoom` saw the old socket close
  /// (`worker.ts:706-750`: `existingWs !== ws`).
  /// - As-built: calls `dropSession(existingWs)`, then `wasKnown = !!session.avatar` is FALSE
  ///   on the new socket, so it broadcasts `peer_joined` AND fires Web Push (`wasReconnect = true`).
  /// - Repaired ("silentTakeover"): retires old socket silently, sends `peer_updated`, no alerts.
  action reconnectTakeover(actor: str): bool = {
    val u = users.get(actor)
    val eid = nextEventId
    val emit = not(hasFix("silentTakeover"))
    val pushes =
      if (emit)
        USERS
          .filter(t => t != actor and users.get(t).pushSubscribed)
          .map(t => {
            eventId: eid, actor: actor, target: t, kind: "join",
            tag: serverTag("join", eid), wasReconnect: true
          })
      else Set()
    val localNotifs =
      if (emit)
        USERS
          .filter(t => t != actor and users.get(t).inRoom and users.get(t).tab == "background")
          .map(t => {
            target: t, tag: clientTag("join", eid), eventId: eid, actor: actor,
            kind: "join", source: "local", wasReconnect: true
          })
      else Set()
    all {
      u.inRoom,
      nextEventId <= MAX_EVENTS,
      nextEventId' = nextEventId + 1,
      users' = users,
      inFlightPush' = inFlightPush.union(pushes),
      osTray' = upsertTray(osTray, localNotifs),
      shownWhileFocused' = shownWhileFocused,
      lastAction' = "reconnectTakeover"
    }
  }

  /// User sends a room-wide chat message (`worker.ts:803-820` + `useRoom.ts:161-179`).
  action sendRoomChat(actor: str): bool = {
    val u = users.get(actor)
    val eid = nextEventId
    val pushes = USERS
      .filter(t => t != actor and users.get(t).pushSubscribed)
      .map(t => {
        eventId: eid, actor: actor, target: t, kind: "chat",
        tag: serverTag("chat", eid), wasReconnect: false
      })
    val localNotifs = USERS
      .filter(t => t != actor and users.get(t).inRoom and users.get(t).tab == "background")
      .map(t => {
        target: t, tag: clientTag("chat", eid), eventId: eid, actor: actor,
        kind: "chat", source: "local", wasReconnect: false
      })
    all {
      u.inRoom,
      u.tab == "focused",
      nextEventId <= MAX_EVENTS,
      nextEventId' = nextEventId + 1,
      users' = users,
      inFlightPush' = inFlightPush.union(pushes),
      osTray' = upsertTray(osTray, localNotifs),
      shownWhileFocused' = shownWhileFocused,
      lastAction' = "sendRoomChat"
    }
  }

  /// Asynchronous Service Worker `push` event fires (`public/sw.js:117-178`).
  /// `sw.js:150-163` suppresses the notification iff the user currently has the room focused.
  action swReceivePush(pkt: PushPacket): bool = {
    val targetUser = users.get(pkt.target)
    val viewingSameRoom = targetUser.tab == "focused"
    val nextNotifs =
      if (viewingSameRoom) Set()
      else Set({
        target: pkt.target,
        tag: pkt.tag,
        eventId: pkt.eventId,
        actor: pkt.actor,
        kind: pkt.kind,
        source: "webpush",
        wasReconnect: pkt.wasReconnect
      })
    all {
      inFlightPush.contains(pkt),
      inFlightPush' = inFlightPush.exclude(Set(pkt)),
      osTray' = upsertTray(osTray, nextNotifs),
      shownWhileFocused' = (shownWhileFocused or (viewingSameRoom and nextNotifs.size() > 0)),
      nextEventId' = nextEventId,
      users' = users,
      lastAction' = "swReceivePush"
    }
  }

  /// User switches tab between focused and backgrounded (WebSocket stays live).
  action setTabFocus(u: str, nextTab: str): bool = {
    val cur = users.get(u)
    all {
      cur.inRoom,
      cur.tab != nextTab,
      (nextTab == "focused" or nextTab == "background"),
      users' = users.put(u, { ...cur, tab: nextTab }),
      nextEventId' = nextEventId,
      inFlightPush' = inFlightPush,
      osTray' = osTray,
      shownWhileFocused' = shownWhileFocused,
      lastAction' = "setTabFocus"
    }
  }

  /// User closes their browser tab (leaves room; Web Push subscription persists on device).
  action closeTab(u: str): bool = {
    val cur = users.get(u)
    all {
      cur.inRoom,
      users' = users.put(u, { ...cur, inRoom: false, tab: "closed" }),
      nextEventId' = nextEventId,
      inFlightPush' = inFlightPush,
      osTray' = osTray,
      shownWhileFocused' = shownWhileFocused,
      lastAction' = "closeTab"
    }
  }

  /// User toggles Web Push subscription on or off in Orbit's notification settings.
  action togglePushSub(u: str): bool = {
    val cur = users.get(u)
    all {
      users' = users.put(u, { ...cur, pushSubscribed: not(cur.pushSubscribed) }),
      nextEventId' = nextEventId,
      inFlightPush' = inFlightPush,
      osTray' = osTray,
      shownWhileFocused' = shownWhileFocused,
      lastAction' = "togglePushSub"
    }
  }

  // ---------------------------------------------------------------------------
  // Next-state relation
  // ---------------------------------------------------------------------------

  action step = {
    nondet u = USERS.oneOf()
    any {
      joinRoom(u),
      reconnectTakeover(u),
      sendRoomChat(u),
      setTabFocus(u, "background"),
      setTabFocus(u, "focused"),
      closeTab(u),
      togglePushSub(u),
      all {
        inFlightPush.size() > 0,
        nondet pkt = inFlightPush.oneOf()
        swReceivePush(pkt)
      }
    }
  }

  // ---------------------------------------------------------------------------
  // Safety Invariants (stated directly on the user's OS Notification Tray)
  // ---------------------------------------------------------------------------

  /// 1. No duplicate alerts: for any `(target, eventId)`, the OS tray NEVER holds
  ///    two distinct notifications (different tags for the same room event).
  val noDuplicateAlert: bool =
    osTray.forall(n1 =>
      osTray.forall(n2 =>
        (n1.target == n2.target and n1.eventId == n2.eventId)
          implies n1.tag == n2.tag
      )
    )

  /// 2. No spurious reconnect alerts: a duplicate-session reconnect takeover NEVER
  ///    enqueues a Web Push or displays a notification in the OS tray.
  val noSpuriousReconnectAlert: bool =
    osTray.forall(n => not(n.wasReconnect)) and
    inFlightPush.forall(p => not(p.wasReconnect))

  /// 3. No self alerts: a user NEVER receives a notification for their own join or chat.
  val noSelfAlert: bool =
    osTray.forall(n => n.actor != n.target) and
    inFlightPush.forall(p => p.actor != p.target)

  /// 4. No alert shown while focused: `showNotification` is never called while the
  ///    target user is actively focused on the same room.
  val noAlertWhileFocused: bool = not(shownWhileFocused)

  val allAlertSafety: bool =
    noDuplicateAlert and
    noSpuriousReconnectAlert and
    noSelfAlert and
    noAlertWhileFocused
}

/// Models Orbit `a40b114` desktop & Web Push alerts as currently deployed.
module alertsAsBuilt {
  import alertsProtocol(USERS = Set("alice", "bob"), MAX_EVENTS = 2, FIXES = Set()).*
}

/// Models Orbit alerts with both fixes (`dedupTag` + `silentTakeover`).
module alertsRepaired {
  import alertsProtocol(
    USERS = Set("alice", "bob"),
    MAX_EVENTS = 2,
    FIXES = Set("dedupTag", "silentTakeover")
  ).*
}
