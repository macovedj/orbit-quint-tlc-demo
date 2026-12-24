// -*- mode: Bluespec; -*-
/**
 * Deterministic scenario witnesses & ITF trace producers for Orbit (`orbit.qnt`).
 *
 * Run with:
 *   quint test specs/orbit-scenarios.qnt --backend=typescript --main=orbitBuiltScenarios --out-itf=specs/traces/built/{test}.itf.json
 *   quint test specs/orbit-scenarios.qnt --backend=typescript --main=orbitRepairedScenarios --out-itf=specs/traces/repaired/{test}.itf.json
 */

module orbitBuiltScenarios {
  import orbitProtocol(PEERS = Set("alice", "bob"), FIXES = Set()).* from "./orbit"

  /// Bug #1: Alice steps into a private Focus Pod (`pod0`) and sends `nearby` chat
  /// inside `useRoom.ts`'s 65ms avatar throttle window. OfficeRoom evaluates
  /// `signal(from, target)` on Alice's stale `"lounge"` position and leaks her
  /// private pod message to Bob in the Lounge.
  run nearbyChatLeaksAcrossPodWallTest =
    init
      .then(connectAndHello("alice"))
      .then(connectAndHello("bob"))
      .then(moveLocal("alice", "pod0"))
      .then(sendNearbyChat("alice"))
      .expect(not(noNearbyChatAcousticLeak))

  /// Bug #2: `OfficeRoom.handleSignal` (`src/worker.ts:850-871`) never checks
  /// `signal(from, target) > 0`, relaying WebRTC offers across acoustic zones.
  run crossZoneSignalRelayedTest =
    init
      .then(connectAndHello("alice"))
      .then(connectAndHello("bob"))
      .then(finishRtcConfig("alice"))
      .then(moveLocal("bob", "pod0"))
      .then(flushAvatarUpdate("bob"))
      .then(moveLocal("alice", "pod0"))
      .then(initiatorSendOffer("alice", "bob"))
      .expect(not(noCrossZoneWebRtcSignal))

  /// Bug #3: Duplicate-session reconnect takeover (`existingWs !== ws`) fires a
  /// spurious "Alice entered Room" Web Push notification (`src/worker.ts:708-750`).
  run reconnectFiresSpuriousPushTest =
    init
      .then(connectAndHello("alice"))
      .then(connectAndHello("bob"))
      .then(toggleBackground("bob"))
      .then(connectAndHello("alice"))
      .expect(not(noSpuriousReconnectPush))

  /// Bug #4: Backgrounded subscribed tab receives TWO distinct-tag desktop
  /// notifications for the same room chat — one from `worker.ts`->`sw.js` Web Push
  /// and one from `useRoom.ts` `showDesktopNotification` (`a40b114`).
  run backgroundTabDoublePushTest =
    init
      .then(connectAndHello("alice"))
      .then(connectAndHello("bob"))
      .then(toggleBackground("bob"))
      .then(sendRoomChat("alice"))
      .expect(not(noDoubleDesktopNotification))

  /// Bug #5: Stale WebRTC offer from Alice's prior session epoch is queued in
  /// Bob's `pendingSignalsRef`, survives `peer_left` (no PC existed yet), and is
  /// applied after Alice reconnects on a new session epoch.
  run staleOfferReplayedAfterReconnectTest =
    init
      .then(connectAndHello("alice"))
      .then(connectAndHello("bob"))
      .then(finishRtcConfig("alice"))
      .then(initiatorSendOffer("alice", "bob"))
      .then(politeReceiveOffer("bob", "alice", 1))
      .then(serverDropSocket(1))
      .then(connectAndHello("alice"))
      .then(finishRtcConfig("bob"))
      .then(politeDrainPendingOffer("bob", "alice"))
      .expect(not(noStaleOfferReplay))

  /// Bug #6: Permanent WebRTC media wedge when polite peer (`bob`) drops &
  /// reconnects via takeover without initiator (`alice`) renegotiating, or when
  /// `applySignal` throws and calls `closePeer` (`src/useMedia.ts:338-340`).
  run politeReconnectWedgesMediaTest =
    init
      .then(connectAndHello("alice"))
      .then(connectAndHello("bob"))
      .then(finishRtcConfig("alice"))
      .then(finishRtcConfig("bob"))
      .then(initiatorSendOffer("alice", "bob"))
      .then(politeReceiveOffer("bob", "alice", 1))
      .then(clientSocketDrop("bob"))
      .then(connectAndHello("bob"))
      .expect(not(noPermanentMediaWedge))
}

module orbitRepairedScenarios {
  import orbitFixes.* from "./orbit"
  import orbitProtocol(PEERS = Set("alice", "bob"), FIXES = ALL_FIXES).* from "./orbit"

  run nearbyChatIsolatedInPodTest =
    init
      .then(connectAndHello("alice"))
      .then(connectAndHello("bob"))
      .then(moveLocal("alice", "pod0"))
      .then(sendNearbyChat("alice"))
      .expect(allSafety and nearbyDeliveries.size() == 0)

  run crossZoneSignalBlockedUntilFlushTest =
    init
      .then(connectAndHello("alice"))
      .then(connectAndHello("bob"))
      .then(finishRtcConfig("alice"))
      .then(moveLocal("bob", "pod0"))
      .then(flushAvatarUpdate("bob"))
      .then(moveLocal("alice", "pod0"))
      .then(initiatorSendOffer("alice", "bob"))
      .expect(allSafety and signalRelays.size() == 0)

  run reconnectSilentTakeoverTest =
    init
      .then(connectAndHello("alice"))
      .then(connectAndHello("bob"))
      .then(toggleBackground("bob"))
      .then(connectAndHello("alice"))
      .expect(allSafety and pushEvents.size() == 0)

  run backgroundTabSingleTagNotificationTest =
    init
      .then(connectAndHello("alice"))
      .then(connectAndHello("bob"))
      .then(toggleBackground("bob"))
      .then(sendRoomChat("alice"))
      .expect(allSafety)

  run staleOfferDroppedAndMediaConvergesTest =
    init
      .then(connectAndHello("alice"))
      .then(connectAndHello("bob"))
      .then(finishRtcConfig("alice"))
      .then(initiatorSendOffer("alice", "bob"))
      .then(politeReceiveOffer("bob", "alice", 1))
      .then(serverDropSocket(1))
      .then(connectAndHello("alice"))
      .then(finishRtcConfig("bob"))
      .then(initiatorSendOffer("alice", "bob"))
      .then(politeReceiveOffer("bob", "alice", 2))
      .expect(
        allSafety and
        media.get(("alice", "bob")).state == "connected" and
        media.get(("bob", "alice")).state == "connected"
      )

  run politeReconnectRecoversMediaTest =
    init
      .then(connectAndHello("alice"))
      .then(connectAndHello("bob"))
      .then(finishRtcConfig("alice"))
      .then(finishRtcConfig("bob"))
      .then(initiatorSendOffer("alice", "bob"))
      .then(politeReceiveOffer("bob", "alice", 1))
      .then(clientSocketDrop("bob"))
      .then(connectAndHello("bob"))
      .then(initiatorSendOffer("alice", "bob"))
      .then(politeReceiveOffer("bob", "alice", 1))
      .expect(
        allSafety and
        media.get(("alice", "bob")).state == "connected" and
        media.get(("bob", "alice")).state == "connected"
      )
}
