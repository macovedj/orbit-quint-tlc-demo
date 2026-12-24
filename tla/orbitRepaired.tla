----------------------------- MODULE orbitRepaired -----------------------------

EXTENDS Integers, Sequences, FiniteSets, TLC, Apalache, Variants

(*
  @type: (() => Set(Str));
*)
ALL_FIXES ==
  { "flushAvatarBeforeNearby",
    "serverGateSignal",
    "silentTakeover",
    "clearPendingOnLeave",
    "recoverMediaWedge",
    "dedupDesktopPush" }

VARIABLE
  (*
    @type: Int;
  *)
  orbitRepaired_orbitProtocol_nextSock

VARIABLE
  (*
    @type: Int;
  *)
  orbitRepaired_orbitProtocol_nextEventId

VARIABLE
  (*
    @type: (Int -> { epoch: Int, owner: Str, zone: Str });
  *)
  orbitRepaired_orbitProtocol_sessions

VARIABLE
  (*
    @type: (Str -> Int);
  *)
  orbitRepaired_orbitProtocol_peersById

(*
  @type: (() => Set(Str));
*)
orbitRepaired_orbitProtocol_PEERS == { "alice", "bob" }

VARIABLE
  (*
    @type: Int;
  *)
  orbitRepaired_orbitProtocol_roomMessages

VARIABLE
  (*
    @type: Int;
  *)
  orbitRepaired_orbitProtocol_hibernatedCount

VARIABLE
  (*
    @type: (Str -> { avatarDirty: Bool, backgrounded: Bool, connEpoch: Int, knownPeers: Set(Str), localZone: Str, pushSubscribed: Bool, rtcReady: Bool, sock: Int, wsStatus: Str });
  *)
  orbitRepaired_orbitProtocol_clients

(*
  @type: (() => { avatarDirty: Bool, backgrounded: Bool, connEpoch: Int, knownPeers: Set(Str), localZone: Str, pushSubscribed: Bool, rtcReady: Bool, sock: Int, wsStatus: Str });
*)
orbitRepaired_orbitProtocol_initClient ==
  [wsStatus |-> "offline",
    sock |-> 0,
    connEpoch |-> 0,
    localZone |-> "lounge",
    avatarDirty |-> FALSE,
    rtcReady |-> FALSE,
    backgrounded |-> FALSE,
    pushSubscribed |-> TRUE,
    knownPeers |-> {}]

VARIABLE
  (*
    @type: (<<Str, Str>> -> { offerEpoch: Int, pendingOfferEpoch: Int, state: Str });
  *)
  orbitRepaired_orbitProtocol_media

(*
  @type: (() => { offerEpoch: Int, pendingOfferEpoch: Int, state: Str });
*)
orbitRepaired_orbitProtocol_initMedia ==
  [state |-> "none", offerEpoch |-> 0, pendingOfferEpoch |-> 0]

VARIABLE
  (*
    @type: Set({ epoch: Int, fromPeer: Str, toPeer: Str });
  *)
  orbitRepaired_orbitProtocol_wireOffers

VARIABLE
  (*
    @type: Set({ eventId: Int, receiver: Str, receiverLocalZoneAtRecv: Str, sender: Str, senderLocalZoneAtSend: Str });
  *)
  orbitRepaired_orbitProtocol_nearbyDeliveries

VARIABLE
  (*
    @type: Set({ fromPeer: Str, fromServerZone: Str, toPeer: Str, toServerZone: Str });
  *)
  orbitRepaired_orbitProtocol_signalRelays

VARIABLE
  (*
    @type: Set({ eventId: Int, kind: Str, source: Str, tag: Str, target: Str, wasReconnect: Bool });
  *)
  orbitRepaired_orbitProtocol_pushEvents

VARIABLE
  (*
    @type: Bool;
  *)
  orbitRepaired_orbitProtocol_staleOfferApplied

VARIABLE
  (*
    @type: { actor: Str, detail: Str, kind: Str, target: Str };
  *)
  orbitRepaired_orbitProtocol_act

(*
  @type: (() => Set(Str));
*)
orbitRepaired_orbitProtocol_ZONES == { "lounge", "pod0", "meeting" }

(*
  @type: ((Str, Str) => Bool);
*)
orbitRepaired_orbitProtocol_canHear(orbitRepaired_orbitProtocol_z1_33, orbitRepaired_orbitProtocol_z2_33) ==
  orbitRepaired_orbitProtocol_z1_33 = orbitRepaired_orbitProtocol_z2_33

(*
  @type: ((Str, Str) => Bool);
*)
orbitRepaired_orbitProtocol_isInitiator(orbitRepaired_orbitProtocol_a_55, orbitRepaired_orbitProtocol_b_55) ==
  (orbitRepaired_orbitProtocol_a_55 = "alice"
      /\ orbitRepaired_orbitProtocol_b_55 /= "alice")
    \/ (orbitRepaired_orbitProtocol_a_55 = "bob"
      /\ orbitRepaired_orbitProtocol_b_55 = "carol")

(*
  @type: (() => Set(<<Str, Str>>));
*)
orbitRepaired_orbitProtocol_allPairs ==
  {
    orbitRepaired_orbitProtocol_pair_204 \in
      orbitRepaired_orbitProtocol_PEERS \X orbitRepaired_orbitProtocol_PEERS:
      orbitRepaired_orbitProtocol_pair_204[1]
        /= orbitRepaired_orbitProtocol_pair_204[2]
  }

(*
  @type: (() => Set(Str));
*)
orbitRepaired_orbitProtocol_FIXES == ALL_FIXES

(*
  @type: (() => Bool);
*)
orbitRepaired_orbitProtocol_doHibernate ==
  orbitRepaired_orbitProtocol_hibernatedCount < 2
    /\ orbitRepaired_orbitProtocol_hibernatedCount'
      := orbitRepaired_orbitProtocol_hibernatedCount + 1
    /\ orbitRepaired_orbitProtocol_roomMessages' := 0
    /\ orbitRepaired_orbitProtocol_peersById'
      := [
        orbitRepaired_orbitProtocol_p_1004 \in orbitRepaired_orbitProtocol_PEERS |->
          LET (*
            @type: (() => Set(Int));
          *)
          orbitRepaired_orbitProtocol_owned ==
            {
              orbitRepaired_orbitProtocol_s_982 \in
                DOMAIN orbitRepaired_orbitProtocol_sessions:
                orbitRepaired_orbitProtocol_sessions[
                  orbitRepaired_orbitProtocol_s_982
                ][
                  "owner"
                ]
                  = orbitRepaired_orbitProtocol_p_1004
            }
          IN
          IF Cardinality((orbitRepaired_orbitProtocol_owned)) > 0
          THEN (LET (*
            @type: ((Int, Int) => Int);
          *)
          __QUINT_LAMBDA0(orbitRepaired_orbitProtocol_acc_999, orbitRepaired_orbitProtocol_s_999) ==
            IF orbitRepaired_orbitProtocol_s_999
              > orbitRepaired_orbitProtocol_acc_999
            THEN orbitRepaired_orbitProtocol_s_999
            ELSE orbitRepaired_orbitProtocol_acc_999
          IN
          ApaFoldSet(__QUINT_LAMBDA0, 0, (orbitRepaired_orbitProtocol_owned)))
          ELSE 0
      ]
    /\ orbitRepaired_orbitProtocol_nextSock'
      := orbitRepaired_orbitProtocol_nextSock
    /\ orbitRepaired_orbitProtocol_nextEventId'
      := orbitRepaired_orbitProtocol_nextEventId
    /\ orbitRepaired_orbitProtocol_sessions'
      := orbitRepaired_orbitProtocol_sessions
    /\ orbitRepaired_orbitProtocol_clients'
      := orbitRepaired_orbitProtocol_clients
    /\ orbitRepaired_orbitProtocol_media' := orbitRepaired_orbitProtocol_media
    /\ orbitRepaired_orbitProtocol_wireOffers'
      := orbitRepaired_orbitProtocol_wireOffers
    /\ orbitRepaired_orbitProtocol_nearbyDeliveries'
      := orbitRepaired_orbitProtocol_nearbyDeliveries
    /\ orbitRepaired_orbitProtocol_signalRelays'
      := orbitRepaired_orbitProtocol_signalRelays
    /\ orbitRepaired_orbitProtocol_pushEvents'
      := orbitRepaired_orbitProtocol_pushEvents
    /\ orbitRepaired_orbitProtocol_staleOfferApplied'
      := orbitRepaired_orbitProtocol_staleOfferApplied
    /\ orbitRepaired_orbitProtocol_act'
      := [kind |-> "doHibernate",
        actor |-> "OfficeRoom",
        target |-> "",
        detail |-> "rehydrate"]

(*
  @type: ((Str) => Bool);
*)
orbitRepaired_orbitProtocol_serverHasPeer(orbitRepaired_orbitProtocol_p_215) ==
  orbitRepaired_orbitProtocol_peersById[orbitRepaired_orbitProtocol_p_215] /= 0

(*
  @type: ((Str) => Bool);
*)
orbitRepaired_orbitProtocol_flushAvatarUpdate(orbitRepaired_orbitProtocol_p_1258) ==
  LET (*
    @type: (() => { avatarDirty: Bool, backgrounded: Bool, connEpoch: Int, knownPeers: Set(Str), localZone: Str, pushSubscribed: Bool, rtcReady: Bool, sock: Int, wsStatus: Str });
  *)
  orbitRepaired_orbitProtocol_c ==
    orbitRepaired_orbitProtocol_clients[orbitRepaired_orbitProtocol_p_1258]
  IN
  (orbitRepaired_orbitProtocol_c)["wsStatus"] = "live"
    /\ (orbitRepaired_orbitProtocol_c)["avatarDirty"]
    /\ (orbitRepaired_orbitProtocol_c)["sock"]
      \in DOMAIN orbitRepaired_orbitProtocol_sessions
    /\ (LET (*
      @type: (() => { epoch: Int, owner: Str, zone: Str });
    *)
    orbitRepaired_orbitProtocol_s ==
      orbitRepaired_orbitProtocol_sessions[
        (orbitRepaired_orbitProtocol_c)["sock"]
      ]
    IN
    orbitRepaired_orbitProtocol_sessions'
        := (LET (*
          @type: (() => (Int -> { epoch: Int, owner: Str, zone: Str }));
        *)
        __quint_var15 == orbitRepaired_orbitProtocol_sessions
        IN
        LET (*
          @type: (() => Set(Int));
        *)
        __quint_var16 == DOMAIN __quint_var15
        IN
        [
          __quint_var17 \in
            {(orbitRepaired_orbitProtocol_c)["sock"]} \union __quint_var16 |->
            IF __quint_var17 = (orbitRepaired_orbitProtocol_c)["sock"]
            THEN [
              (orbitRepaired_orbitProtocol_s) EXCEPT
                !["zone"] = (orbitRepaired_orbitProtocol_c)["localZone"]
            ]
            ELSE (__quint_var15)[__quint_var17]
        ])
      /\ orbitRepaired_orbitProtocol_clients'
        := (LET (*
          @type: (() => (Str -> { avatarDirty: Bool, backgrounded: Bool, connEpoch: Int, knownPeers: Set(Str), localZone: Str, pushSubscribed: Bool, rtcReady: Bool, sock: Int, wsStatus: Str }));
        *)
        __quint_var18 == orbitRepaired_orbitProtocol_clients
        IN
        LET (*
          @type: (() => Set(Str));
        *)
        __quint_var19 == DOMAIN __quint_var18
        IN
        [
          __quint_var20 \in
            {orbitRepaired_orbitProtocol_p_1258} \union __quint_var19 |->
            IF __quint_var20 = orbitRepaired_orbitProtocol_p_1258
            THEN [
              (orbitRepaired_orbitProtocol_c) EXCEPT
                !["avatarDirty"] = FALSE
            ]
            ELSE (__quint_var18)[__quint_var20]
        ])
      /\ orbitRepaired_orbitProtocol_nextSock'
        := orbitRepaired_orbitProtocol_nextSock
      /\ orbitRepaired_orbitProtocol_nextEventId'
        := orbitRepaired_orbitProtocol_nextEventId
      /\ orbitRepaired_orbitProtocol_peersById'
        := orbitRepaired_orbitProtocol_peersById
      /\ orbitRepaired_orbitProtocol_roomMessages'
        := orbitRepaired_orbitProtocol_roomMessages
      /\ orbitRepaired_orbitProtocol_hibernatedCount'
        := orbitRepaired_orbitProtocol_hibernatedCount
      /\ orbitRepaired_orbitProtocol_media' := orbitRepaired_orbitProtocol_media
      /\ orbitRepaired_orbitProtocol_wireOffers'
        := orbitRepaired_orbitProtocol_wireOffers
      /\ orbitRepaired_orbitProtocol_nearbyDeliveries'
        := orbitRepaired_orbitProtocol_nearbyDeliveries
      /\ orbitRepaired_orbitProtocol_signalRelays'
        := orbitRepaired_orbitProtocol_signalRelays
      /\ orbitRepaired_orbitProtocol_pushEvents'
        := orbitRepaired_orbitProtocol_pushEvents
      /\ orbitRepaired_orbitProtocol_staleOfferApplied'
        := orbitRepaired_orbitProtocol_staleOfferApplied
      /\ orbitRepaired_orbitProtocol_act'
        := [kind |-> "flushAvatarUpdate",
          actor |-> orbitRepaired_orbitProtocol_p_1258,
          target |-> "",
          detail |-> (orbitRepaired_orbitProtocol_c)["localZone"]])

(*
  @type: ((Str) => Bool);
*)
orbitRepaired_orbitProtocol_finishRtcConfig(orbitRepaired_orbitProtocol_p_1329) ==
  LET (*
    @type: (() => { avatarDirty: Bool, backgrounded: Bool, connEpoch: Int, knownPeers: Set(Str), localZone: Str, pushSubscribed: Bool, rtcReady: Bool, sock: Int, wsStatus: Str });
  *)
  orbitRepaired_orbitProtocol_c ==
    orbitRepaired_orbitProtocol_clients[orbitRepaired_orbitProtocol_p_1329]
  IN
  ~((orbitRepaired_orbitProtocol_c)["rtcReady"])
    /\ orbitRepaired_orbitProtocol_clients'
      := (LET (*
        @type: (() => (Str -> { avatarDirty: Bool, backgrounded: Bool, connEpoch: Int, knownPeers: Set(Str), localZone: Str, pushSubscribed: Bool, rtcReady: Bool, sock: Int, wsStatus: Str }));
      *)
      __quint_var21 == orbitRepaired_orbitProtocol_clients
      IN
      LET (*@type: (() => Set(Str)); *) __quint_var22 == DOMAIN __quint_var21 IN
      [
        __quint_var23 \in
          {orbitRepaired_orbitProtocol_p_1329} \union __quint_var22 |->
          IF __quint_var23 = orbitRepaired_orbitProtocol_p_1329
          THEN [ (orbitRepaired_orbitProtocol_c) EXCEPT !["rtcReady"] = TRUE ]
          ELSE (__quint_var21)[__quint_var23]
      ])
    /\ orbitRepaired_orbitProtocol_nextSock'
      := orbitRepaired_orbitProtocol_nextSock
    /\ orbitRepaired_orbitProtocol_nextEventId'
      := orbitRepaired_orbitProtocol_nextEventId
    /\ orbitRepaired_orbitProtocol_sessions'
      := orbitRepaired_orbitProtocol_sessions
    /\ orbitRepaired_orbitProtocol_peersById'
      := orbitRepaired_orbitProtocol_peersById
    /\ orbitRepaired_orbitProtocol_roomMessages'
      := orbitRepaired_orbitProtocol_roomMessages
    /\ orbitRepaired_orbitProtocol_hibernatedCount'
      := orbitRepaired_orbitProtocol_hibernatedCount
    /\ orbitRepaired_orbitProtocol_media' := orbitRepaired_orbitProtocol_media
    /\ orbitRepaired_orbitProtocol_wireOffers'
      := orbitRepaired_orbitProtocol_wireOffers
    /\ orbitRepaired_orbitProtocol_nearbyDeliveries'
      := orbitRepaired_orbitProtocol_nearbyDeliveries
    /\ orbitRepaired_orbitProtocol_signalRelays'
      := orbitRepaired_orbitProtocol_signalRelays
    /\ orbitRepaired_orbitProtocol_pushEvents'
      := orbitRepaired_orbitProtocol_pushEvents
    /\ orbitRepaired_orbitProtocol_staleOfferApplied'
      := orbitRepaired_orbitProtocol_staleOfferApplied
    /\ orbitRepaired_orbitProtocol_act'
      := [kind |-> "finishRtcConfig",
        actor |-> orbitRepaired_orbitProtocol_p_1329,
        target |-> "",
        detail |-> "ready"]

(*
  @type: ((Str) => Bool);
*)
orbitRepaired_orbitProtocol_toggleBackground(orbitRepaired_orbitProtocol_p_1404) ==
  LET (*
    @type: (() => { avatarDirty: Bool, backgrounded: Bool, connEpoch: Int, knownPeers: Set(Str), localZone: Str, pushSubscribed: Bool, rtcReady: Bool, sock: Int, wsStatus: Str });
  *)
  orbitRepaired_orbitProtocol_c ==
    orbitRepaired_orbitProtocol_clients[orbitRepaired_orbitProtocol_p_1404]
  IN
  orbitRepaired_orbitProtocol_clients'
      := (LET (*
        @type: (() => (Str -> { avatarDirty: Bool, backgrounded: Bool, connEpoch: Int, knownPeers: Set(Str), localZone: Str, pushSubscribed: Bool, rtcReady: Bool, sock: Int, wsStatus: Str }));
      *)
      __quint_var24 == orbitRepaired_orbitProtocol_clients
      IN
      LET (*@type: (() => Set(Str)); *) __quint_var25 == DOMAIN __quint_var24 IN
      [
        __quint_var26 \in
          {orbitRepaired_orbitProtocol_p_1404} \union __quint_var25 |->
          IF __quint_var26 = orbitRepaired_orbitProtocol_p_1404
          THEN [
            (orbitRepaired_orbitProtocol_c) EXCEPT
              !["backgrounded"] =
                ~((orbitRepaired_orbitProtocol_c)["backgrounded"])
          ]
          ELSE (__quint_var24)[__quint_var26]
      ])
    /\ orbitRepaired_orbitProtocol_nextSock'
      := orbitRepaired_orbitProtocol_nextSock
    /\ orbitRepaired_orbitProtocol_nextEventId'
      := orbitRepaired_orbitProtocol_nextEventId
    /\ orbitRepaired_orbitProtocol_sessions'
      := orbitRepaired_orbitProtocol_sessions
    /\ orbitRepaired_orbitProtocol_peersById'
      := orbitRepaired_orbitProtocol_peersById
    /\ orbitRepaired_orbitProtocol_roomMessages'
      := orbitRepaired_orbitProtocol_roomMessages
    /\ orbitRepaired_orbitProtocol_hibernatedCount'
      := orbitRepaired_orbitProtocol_hibernatedCount
    /\ orbitRepaired_orbitProtocol_media' := orbitRepaired_orbitProtocol_media
    /\ orbitRepaired_orbitProtocol_wireOffers'
      := orbitRepaired_orbitProtocol_wireOffers
    /\ orbitRepaired_orbitProtocol_nearbyDeliveries'
      := orbitRepaired_orbitProtocol_nearbyDeliveries
    /\ orbitRepaired_orbitProtocol_signalRelays'
      := orbitRepaired_orbitProtocol_signalRelays
    /\ orbitRepaired_orbitProtocol_pushEvents'
      := orbitRepaired_orbitProtocol_pushEvents
    /\ orbitRepaired_orbitProtocol_staleOfferApplied'
      := orbitRepaired_orbitProtocol_staleOfferApplied
    /\ orbitRepaired_orbitProtocol_act'
      := [kind |-> "toggleBackground",
        actor |-> orbitRepaired_orbitProtocol_p_1404,
        target |-> "",
        detail |->
          IF (orbitRepaired_orbitProtocol_c)["backgrounded"]
          THEN "foreground"
          ELSE "background"]

(*
  @type: (() => Bool);
*)
orbitRepaired_orbitProtocol_roomSessionBijection ==
  (\A orbitRepaired_orbitProtocol_s_2545 \in DOMAIN orbitRepaired_orbitProtocol_sessions:
      LET (*
        @type: (() => Str);
      *)
      orbitRepaired_orbitProtocol_owner ==
        orbitRepaired_orbitProtocol_sessions[orbitRepaired_orbitProtocol_s_2545][
          "owner"
        ]
      IN
      orbitRepaired_orbitProtocol_owner = ""
        \/ orbitRepaired_orbitProtocol_peersById[
          (orbitRepaired_orbitProtocol_owner)
        ]
          = orbitRepaired_orbitProtocol_s_2545)
    /\ (\A orbitRepaired_orbitProtocol_p_2570 \in orbitRepaired_orbitProtocol_PEERS:
      LET (*
        @type: (() => Int);
      *)
      orbitRepaired_orbitProtocol_s ==
        orbitRepaired_orbitProtocol_peersById[
          orbitRepaired_orbitProtocol_p_2570
        ]
      IN
      orbitRepaired_orbitProtocol_s = 0
        \/ (orbitRepaired_orbitProtocol_s
            \in DOMAIN orbitRepaired_orbitProtocol_sessions
          /\ orbitRepaired_orbitProtocol_sessions[
            (orbitRepaired_orbitProtocol_s)
          ][
            "owner"
          ]
            = orbitRepaired_orbitProtocol_p_2570))

(*
  @type: (() => Bool);
*)
orbitRepaired_orbitProtocol_noNearbyChatAcousticLeak ==
  \A orbitRepaired_orbitProtocol_d_2584 \in orbitRepaired_orbitProtocol_nearbyDeliveries:
    orbitRepaired_orbitProtocol_canHear(orbitRepaired_orbitProtocol_d_2584[
      "senderLocalZoneAtSend"
    ], orbitRepaired_orbitProtocol_d_2584["receiverLocalZoneAtRecv"])

(*
  @type: (() => Bool);
*)
orbitRepaired_orbitProtocol_noCrossZoneWebRtcSignal ==
  \A orbitRepaired_orbitProtocol_r_2597 \in orbitRepaired_orbitProtocol_signalRelays:
    orbitRepaired_orbitProtocol_canHear(orbitRepaired_orbitProtocol_r_2597[
      "fromServerZone"
    ], orbitRepaired_orbitProtocol_r_2597["toServerZone"])

(*
  @type: (() => Bool);
*)
orbitRepaired_orbitProtocol_noSpuriousReconnectPush ==
  \A orbitRepaired_orbitProtocol_e_2607 \in orbitRepaired_orbitProtocol_pushEvents:
    ~(orbitRepaired_orbitProtocol_e_2607["wasReconnect"])

(*
  @type: (() => Bool);
*)
orbitRepaired_orbitProtocol_noDoubleDesktopNotification ==
  \A orbitRepaired_orbitProtocol_e1_2648 \in orbitRepaired_orbitProtocol_pushEvents:
    \A orbitRepaired_orbitProtocol_e2_2646 \in orbitRepaired_orbitProtocol_pushEvents:
      (orbitRepaired_orbitProtocol_e1_2648["eventId"]
            = orbitRepaired_orbitProtocol_e2_2646["eventId"]
          /\ orbitRepaired_orbitProtocol_e1_2648["target"]
            = orbitRepaired_orbitProtocol_e2_2646["target"])
        /\ orbitRepaired_orbitProtocol_e1_2648["source"]
          /= orbitRepaired_orbitProtocol_e2_2646["source"]
        => orbitRepaired_orbitProtocol_e1_2648["tag"]
          = orbitRepaired_orbitProtocol_e2_2646["tag"]

(*
  @type: (() => Bool);
*)
orbitRepaired_orbitProtocol_noStaleOfferReplay ==
  ~orbitRepaired_orbitProtocol_staleOfferApplied

(*
  @type: (() => Bool);
*)
orbitRepaired_orbitProtocol_init ==
  orbitRepaired_orbitProtocol_nextSock = 1
    /\ orbitRepaired_orbitProtocol_nextEventId = 1
    /\ orbitRepaired_orbitProtocol_sessions = SetAsFun({})
    /\ orbitRepaired_orbitProtocol_peersById
      = [
        orbitRepaired_orbitProtocol___245 \in orbitRepaired_orbitProtocol_PEERS |->
          0
      ]
    /\ orbitRepaired_orbitProtocol_roomMessages = 0
    /\ orbitRepaired_orbitProtocol_hibernatedCount = 0
    /\ orbitRepaired_orbitProtocol_clients
      = [
        orbitRepaired_orbitProtocol___258 \in orbitRepaired_orbitProtocol_PEERS |->
          orbitRepaired_orbitProtocol_initClient
      ]
    /\ orbitRepaired_orbitProtocol_media
      = [
        orbitRepaired_orbitProtocol___265 \in
          orbitRepaired_orbitProtocol_allPairs |->
          orbitRepaired_orbitProtocol_initMedia
      ]
    /\ orbitRepaired_orbitProtocol_wireOffers = {}
    /\ orbitRepaired_orbitProtocol_nearbyDeliveries = {}
    /\ orbitRepaired_orbitProtocol_signalRelays = {}
    /\ orbitRepaired_orbitProtocol_pushEvents = {}
    /\ orbitRepaired_orbitProtocol_staleOfferApplied = FALSE
    /\ orbitRepaired_orbitProtocol_act
      = [kind |-> "init", actor |-> "", target |-> "", detail |-> ""]

(*
  @type: ((Str) => Bool);
*)
orbitRepaired_orbitProtocol_hasFix(orbitRepaired_orbitProtocol_name_63) ==
  orbitRepaired_orbitProtocol_name_63 \in orbitRepaired_orbitProtocol_FIXES

(*
  @type: ((Str) => Bool);
*)
orbitRepaired_orbitProtocol_clientSocketDrop(orbitRepaired_orbitProtocol_p_746) ==
  LET (*
    @type: (() => { avatarDirty: Bool, backgrounded: Bool, connEpoch: Int, knownPeers: Set(Str), localZone: Str, pushSubscribed: Bool, rtcReady: Bool, sock: Int, wsStatus: Str });
  *)
  orbitRepaired_orbitProtocol_c ==
    orbitRepaired_orbitProtocol_clients[orbitRepaired_orbitProtocol_p_746]
  IN
  (orbitRepaired_orbitProtocol_c)["wsStatus"] = "live"
    /\ orbitRepaired_orbitProtocol_clients'
      := (LET (*
        @type: (() => (Str -> { avatarDirty: Bool, backgrounded: Bool, connEpoch: Int, knownPeers: Set(Str), localZone: Str, pushSubscribed: Bool, rtcReady: Bool, sock: Int, wsStatus: Str }));
      *)
      __quint_var6 == orbitRepaired_orbitProtocol_clients
      IN
      LET (*@type: (() => Set(Str)); *) __quint_var7 == DOMAIN __quint_var6 IN
      [
        __quint_var8 \in {orbitRepaired_orbitProtocol_p_746} \union __quint_var7 |->
          IF __quint_var8 = orbitRepaired_orbitProtocol_p_746
          THEN [
            [
              [
                (orbitRepaired_orbitProtocol_c) EXCEPT
                  !["wsStatus"] = "offline"
              ] EXCEPT
                !["sock"] = 0
            ] EXCEPT
              !["knownPeers"] = {}
          ]
          ELSE (__quint_var6)[__quint_var8]
      ])
    /\ orbitRepaired_orbitProtocol_media'
      := [
        orbitRepaired_orbitProtocol_pair_696 \in
          orbitRepaired_orbitProtocol_allPairs |->
          IF orbitRepaired_orbitProtocol_pair_696[1]
            = orbitRepaired_orbitProtocol_p_746
          THEN [state |-> "none", offerEpoch |-> 0, pendingOfferEpoch |-> 0]
          ELSE orbitRepaired_orbitProtocol_media[
            orbitRepaired_orbitProtocol_pair_696
          ]
      ]
    /\ orbitRepaired_orbitProtocol_nextSock'
      := orbitRepaired_orbitProtocol_nextSock
    /\ orbitRepaired_orbitProtocol_nextEventId'
      := orbitRepaired_orbitProtocol_nextEventId
    /\ orbitRepaired_orbitProtocol_sessions'
      := orbitRepaired_orbitProtocol_sessions
    /\ orbitRepaired_orbitProtocol_peersById'
      := orbitRepaired_orbitProtocol_peersById
    /\ orbitRepaired_orbitProtocol_roomMessages'
      := orbitRepaired_orbitProtocol_roomMessages
    /\ orbitRepaired_orbitProtocol_hibernatedCount'
      := orbitRepaired_orbitProtocol_hibernatedCount
    /\ orbitRepaired_orbitProtocol_wireOffers'
      := orbitRepaired_orbitProtocol_wireOffers
    /\ orbitRepaired_orbitProtocol_nearbyDeliveries'
      := orbitRepaired_orbitProtocol_nearbyDeliveries
    /\ orbitRepaired_orbitProtocol_signalRelays'
      := orbitRepaired_orbitProtocol_signalRelays
    /\ orbitRepaired_orbitProtocol_pushEvents'
      := orbitRepaired_orbitProtocol_pushEvents
    /\ orbitRepaired_orbitProtocol_staleOfferApplied'
      := orbitRepaired_orbitProtocol_staleOfferApplied
    /\ orbitRepaired_orbitProtocol_act'
      := [kind |-> "clientSocketDrop",
        actor |-> orbitRepaired_orbitProtocol_p_746,
        target |-> "",
        detail |-> "half-open"]

(*
  @type: ((Str) => Str);
*)
orbitRepaired_orbitProtocol_serverZoneOf(orbitRepaired_orbitProtocol_p_231) ==
  IF orbitRepaired_orbitProtocol_serverHasPeer(orbitRepaired_orbitProtocol_p_231)
  THEN orbitRepaired_orbitProtocol_sessions[
    orbitRepaired_orbitProtocol_peersById[orbitRepaired_orbitProtocol_p_231]
  ][
    "zone"
  ]
  ELSE ""

(*
  @type: (() => Bool);
*)
orbitRepaired_orbitProtocol_noPermanentMediaWedge ==
  \A orbitRepaired_orbitProtocol_pair_2802 \in orbitRepaired_orbitProtocol_allPairs:
    LET (*
      @type: (() => Str);
    *)
    orbitRepaired_orbitProtocol_a == orbitRepaired_orbitProtocol_pair_2802[1]
    IN
    LET (*
      @type: (() => Str);
    *)
    orbitRepaired_orbitProtocol_b == orbitRepaired_orbitProtocol_pair_2802[2]
    IN
    LET (*
      @type: (() => { offerEpoch: Int, pendingOfferEpoch: Int, state: Str });
    *)
    orbitRepaired_orbitProtocol_ma ==
      orbitRepaired_orbitProtocol_media[
        <<(orbitRepaired_orbitProtocol_a), (orbitRepaired_orbitProtocol_b)>>
      ]
    IN
    LET (*
      @type: (() => { offerEpoch: Int, pendingOfferEpoch: Int, state: Str });
    *)
    orbitRepaired_orbitProtocol_mb ==
      orbitRepaired_orbitProtocol_media[
        <<(orbitRepaired_orbitProtocol_b), (orbitRepaired_orbitProtocol_a)>>
      ]
    IN
    LET (*
      @type: (() => { avatarDirty: Bool, backgrounded: Bool, connEpoch: Int, knownPeers: Set(Str), localZone: Str, pushSubscribed: Bool, rtcReady: Bool, sock: Int, wsStatus: Str });
    *)
    orbitRepaired_orbitProtocol_ca ==
      orbitRepaired_orbitProtocol_clients[(orbitRepaired_orbitProtocol_a)]
    IN
    LET (*
      @type: (() => { avatarDirty: Bool, backgrounded: Bool, connEpoch: Int, knownPeers: Set(Str), localZone: Str, pushSubscribed: Bool, rtcReady: Bool, sock: Int, wsStatus: Str });
    *)
    orbitRepaired_orbitProtocol_cb ==
      orbitRepaired_orbitProtocol_clients[(orbitRepaired_orbitProtocol_b)]
    IN
    LET (*
      @type: (() => Bool);
    *)
    orbitRepaired_orbitProtocol_bothLiveInRange ==
      ((((((((orbitRepaired_orbitProtocol_ca)["wsStatus"] = "live"
                      /\ (orbitRepaired_orbitProtocol_cb)["wsStatus"] = "live")
                    /\ (orbitRepaired_orbitProtocol_ca)["rtcReady"])
                  /\ (orbitRepaired_orbitProtocol_cb)["rtcReady"])
                /\ orbitRepaired_orbitProtocol_b
                  \in (orbitRepaired_orbitProtocol_ca)["knownPeers"])
              /\ orbitRepaired_orbitProtocol_a
                \in (orbitRepaired_orbitProtocol_cb)["knownPeers"])
            /\ orbitRepaired_orbitProtocol_canHear((orbitRepaired_orbitProtocol_ca)[
              "localZone"
            ], (orbitRepaired_orbitProtocol_cb)["localZone"]))
          /\ ~((orbitRepaired_orbitProtocol_ca)["avatarDirty"]))
        /\ ~((orbitRepaired_orbitProtocol_cb)["avatarDirty"])
    IN
    LET (*
      @type: (() => Bool);
    *)
    orbitRepaired_orbitProtocol_offerInFlight ==
      \E orbitRepaired_orbitProtocol_o_2749 \in orbitRepaired_orbitProtocol_wireOffers:
        orbitRepaired_orbitProtocol_o_2749["fromPeer"]
            = orbitRepaired_orbitProtocol_a
          /\ orbitRepaired_orbitProtocol_o_2749["toPeer"]
            = orbitRepaired_orbitProtocol_b
    IN
    LET (*
      @type: (() => Bool);
    *)
    orbitRepaired_orbitProtocol_stuckAsymmetric ==
      ((((orbitRepaired_orbitProtocol_isInitiator((orbitRepaired_orbitProtocol_a),
                (orbitRepaired_orbitProtocol_b))
                /\ orbitRepaired_orbitProtocol_bothLiveInRange)
              /\ ((orbitRepaired_orbitProtocol_ma)["state"] = "connected"
                \/ (orbitRepaired_orbitProtocol_ma)["state"] = "offer_sent"))
            /\ (orbitRepaired_orbitProtocol_mb)["state"] = "none")
          /\ (orbitRepaired_orbitProtocol_mb)["pendingOfferEpoch"] = 0)
        /\ ~orbitRepaired_orbitProtocol_offerInFlight
    IN
    (orbitRepaired_orbitProtocol_ma)["state"] /= "error_closed"
      /\ ~orbitRepaired_orbitProtocol_stuckAsymmetric

(*
  @type: (() => Bool);
*)
q_init == orbitRepaired_orbitProtocol_init

(*
  @type: ((Str) => Bool);
*)
orbitRepaired_orbitProtocol_connectAndHello(orbitRepaired_orbitProtocol_p_649) ==
  LET (*
    @type: (() => { avatarDirty: Bool, backgrounded: Bool, connEpoch: Int, knownPeers: Set(Str), localZone: Str, pushSubscribed: Bool, rtcReady: Bool, sock: Int, wsStatus: Str });
  *)
  orbitRepaired_orbitProtocol_c ==
    orbitRepaired_orbitProtocol_clients[orbitRepaired_orbitProtocol_p_649]
  IN
  LET (*
    @type: (() => Int);
  *)
  orbitRepaired_orbitProtocol_sNew == orbitRepaired_orbitProtocol_nextSock
  IN
  LET (*
    @type: (() => Int);
  *)
  orbitRepaired_orbitProtocol_newEpoch ==
    (orbitRepaired_orbitProtocol_c)["connEpoch"] + 1
  IN
  LET (*
    @type: (() => Int);
  *)
  orbitRepaired_orbitProtocol_oldSock ==
    orbitRepaired_orbitProtocol_peersById[orbitRepaired_orbitProtocol_p_649]
  IN
  LET (*
    @type: (() => Bool);
  *)
  orbitRepaired_orbitProtocol_isTakeover ==
    orbitRepaired_orbitProtocol_oldSock /= 0
  IN
  LET (*
    @type: (() => Int);
  *)
  orbitRepaired_orbitProtocol_eid == orbitRepaired_orbitProtocol_nextEventId
  IN
  LET (*
    @type: (() => (Int -> { epoch: Int, owner: Str, zone: Str }));
  *)
  orbitRepaired_orbitProtocol_sessionsAfterEvict ==
    IF orbitRepaired_orbitProtocol_isTakeover
    THEN [
      orbitRepaired_orbitProtocol_k_332 \in
        DOMAIN orbitRepaired_orbitProtocol_sessions
          \ {(orbitRepaired_orbitProtocol_oldSock)} |->
        orbitRepaired_orbitProtocol_sessions[orbitRepaired_orbitProtocol_k_332]
    ]
    ELSE orbitRepaired_orbitProtocol_sessions
  IN
  LET (*
    @type: (() => (Int -> { epoch: Int, owner: Str, zone: Str }));
  *)
  orbitRepaired_orbitProtocol_nextSessions ==
    LET (*
      @type: (() => (Int -> { epoch: Int, owner: Str, zone: Str }));
    *)
    __quint_var0 == orbitRepaired_orbitProtocol_sessionsAfterEvict
    IN
    LET (*@type: (() => Set(Int)); *) __quint_var1 == DOMAIN __quint_var0 IN
    [
      __quint_var2 \in {(orbitRepaired_orbitProtocol_sNew)} \union __quint_var1 |->
        IF __quint_var2 = orbitRepaired_orbitProtocol_sNew
        THEN [owner |-> orbitRepaired_orbitProtocol_p_649,
          zone |-> (orbitRepaired_orbitProtocol_c)["localZone"],
          epoch |-> orbitRepaired_orbitProtocol_newEpoch]
        ELSE (__quint_var0)[__quint_var2]
    ]
  IN
  LET (*
    @type: (() => (Str -> Int));
  *)
  orbitRepaired_orbitProtocol_nextPeersById ==
    LET (*
      @type: (() => (Str -> Int));
    *)
    __quint_var3 == orbitRepaired_orbitProtocol_peersById
    IN
    LET (*@type: (() => Set(Str)); *) __quint_var4 == DOMAIN __quint_var3 IN
    [
      __quint_var5 \in {orbitRepaired_orbitProtocol_p_649} \union __quint_var4 |->
        IF __quint_var5 = orbitRepaired_orbitProtocol_p_649
        THEN orbitRepaired_orbitProtocol_sNew
        ELSE (__quint_var3)[__quint_var5]
    ]
  IN
  LET (*
    @type: (() => Set(Str));
  *)
  orbitRepaired_orbitProtocol_livePeersOnServer ==
    {
      orbitRepaired_orbitProtocol_q_362 \in orbitRepaired_orbitProtocol_PEERS:
        (orbitRepaired_orbitProtocol_nextPeersById)[
          orbitRepaired_orbitProtocol_q_362
        ]
          /= 0
    }
  IN
  LET (*
    @type: (() => (Str -> { avatarDirty: Bool, backgrounded: Bool, connEpoch: Int, knownPeers: Set(Str), localZone: Str, pushSubscribed: Bool, rtcReady: Bool, sock: Int, wsStatus: Str }));
  *)
  orbitRepaired_orbitProtocol_nextClients ==
    [
      orbitRepaired_orbitProtocol_q_411 \in orbitRepaired_orbitProtocol_PEERS |->
        IF orbitRepaired_orbitProtocol_q_411 = orbitRepaired_orbitProtocol_p_649
        THEN [
          [
            [
              [
                [
                  (orbitRepaired_orbitProtocol_c) EXCEPT
                    !["wsStatus"] = "live"
                ] EXCEPT
                  !["sock"] = orbitRepaired_orbitProtocol_sNew
              ] EXCEPT
                !["connEpoch"] = orbitRepaired_orbitProtocol_newEpoch
            ] EXCEPT
              !["avatarDirty"] = FALSE
          ] EXCEPT
            !["knownPeers"] =
              orbitRepaired_orbitProtocol_livePeersOnServer
                \ {orbitRepaired_orbitProtocol_p_649}
        ]
        ELSE LET (*
          @type: (() => { avatarDirty: Bool, backgrounded: Bool, connEpoch: Int, knownPeers: Set(Str), localZone: Str, pushSubscribed: Bool, rtcReady: Bool, sock: Int, wsStatus: Str });
        *)
        orbitRepaired_orbitProtocol_cq ==
          orbitRepaired_orbitProtocol_clients[orbitRepaired_orbitProtocol_q_411]
        IN
        IF (orbitRepaired_orbitProtocol_cq)["wsStatus"] = "live"
        THEN [
          (orbitRepaired_orbitProtocol_cq) EXCEPT
            !["knownPeers"] =
              (orbitRepaired_orbitProtocol_cq)["knownPeers"]
                \union {orbitRepaired_orbitProtocol_p_649}
        ]
        ELSE orbitRepaired_orbitProtocol_cq
    ]
  IN
  LET (*
    @type: (() => Bool);
  *)
  orbitRepaired_orbitProtocol_shouldPushJoin ==
    ~(orbitRepaired_orbitProtocol_isTakeover
      /\ orbitRepaired_orbitProtocol_hasFix("silentTakeover"))
  IN
  LET (*
    @type: (() => Set({ eventId: Int, kind: Str, source: Str, tag: Str, target: Str, wasReconnect: Bool }));
  *)
  orbitRepaired_orbitProtocol_webPushes ==
    IF orbitRepaired_orbitProtocol_shouldPushJoin
    THEN {
      ([eventId |-> orbitRepaired_orbitProtocol_eid,
        target |-> orbitRepaired_orbitProtocol_q_458,
        kind |-> "join",
        source |-> "webpush",
        tag |->
          IF orbitRepaired_orbitProtocol_hasFix("dedupDesktopPush")
          THEN "join-shared"
          ELSE "join-server-ts",
        wasReconnect |-> orbitRepaired_orbitProtocol_isTakeover]):
        orbitRepaired_orbitProtocol_q_458 \in
          {
            orbitRepaired_orbitProtocol_q_438 \in
              orbitRepaired_orbitProtocol_PEERS:
              (orbitRepaired_orbitProtocol_q_438
                    /= orbitRepaired_orbitProtocol_p_649
                  /\ orbitRepaired_orbitProtocol_clients[
                    orbitRepaired_orbitProtocol_q_438
                  ][
                    "pushSubscribed"
                  ])
                /\ orbitRepaired_orbitProtocol_clients[
                  orbitRepaired_orbitProtocol_q_438
                ][
                  "backgrounded"
                ]
          }
    }
    ELSE {}
  IN
  LET (*
    @type: (() => Set({ eventId: Int, kind: Str, source: Str, tag: Str, target: Str, wasReconnect: Bool }));
  *)
  orbitRepaired_orbitProtocol_localPushes ==
    IF orbitRepaired_orbitProtocol_shouldPushJoin
    THEN {
      ([eventId |-> orbitRepaired_orbitProtocol_eid,
        target |-> orbitRepaired_orbitProtocol_q_503,
        kind |-> "join",
        source |-> "local",
        tag |->
          IF orbitRepaired_orbitProtocol_hasFix("dedupDesktopPush")
          THEN "join-shared"
          ELSE "join-client-ts",
        wasReconnect |-> orbitRepaired_orbitProtocol_isTakeover]):
        orbitRepaired_orbitProtocol_q_503 \in
          {
            orbitRepaired_orbitProtocol_q_483 \in
              orbitRepaired_orbitProtocol_PEERS:
              (orbitRepaired_orbitProtocol_q_483
                    /= orbitRepaired_orbitProtocol_p_649
                  /\ orbitRepaired_orbitProtocol_clients[
                    orbitRepaired_orbitProtocol_q_483
                  ][
                    "wsStatus"
                  ]
                    = "live")
                /\ orbitRepaired_orbitProtocol_clients[
                  orbitRepaired_orbitProtocol_q_483
                ][
                  "backgrounded"
                ]
          }
    }
    ELSE {}
  IN
  LET (*
    @type: (() => (<<Str, Str>> -> { offerEpoch: Int, pendingOfferEpoch: Int, state: Str }));
  *)
  orbitRepaired_orbitProtocol_nextMedia ==
    [
      orbitRepaired_orbitProtocol_pair_553 \in
        orbitRepaired_orbitProtocol_allPairs |->
        LET (*
          @type: (() => { offerEpoch: Int, pendingOfferEpoch: Int, state: Str });
        *)
        orbitRepaired_orbitProtocol_m ==
          orbitRepaired_orbitProtocol_media[
            orbitRepaired_orbitProtocol_pair_553
          ]
        IN
        IF orbitRepaired_orbitProtocol_pair_553[1]
          = orbitRepaired_orbitProtocol_p_649
        THEN [state |-> "none",
          offerEpoch |-> 0,
          pendingOfferEpoch |->
            IF orbitRepaired_orbitProtocol_hasFix("clearPendingOnLeave")
            THEN 0
            ELSE (orbitRepaired_orbitProtocol_m)["pendingOfferEpoch"]]
        ELSE IF (orbitRepaired_orbitProtocol_pair_553[2]
              = orbitRepaired_orbitProtocol_p_649
            /\ orbitRepaired_orbitProtocol_hasFix("recoverMediaWedge"))
          /\ orbitRepaired_orbitProtocol_isTakeover
        THEN [state |-> "none", offerEpoch |-> 0, pendingOfferEpoch |-> 0]
        ELSE orbitRepaired_orbitProtocol_m
    ]
  IN
  ((orbitRepaired_orbitProtocol_c)["wsStatus"] = "offline"
      \/ (orbitRepaired_orbitProtocol_c)["wsStatus"] = "live")
    /\ orbitRepaired_orbitProtocol_nextSock <= 8
    /\ orbitRepaired_orbitProtocol_nextSock'
      := orbitRepaired_orbitProtocol_nextSock + 1
    /\ orbitRepaired_orbitProtocol_nextEventId'
      := orbitRepaired_orbitProtocol_nextEventId + 1
    /\ orbitRepaired_orbitProtocol_sessions'
      := orbitRepaired_orbitProtocol_nextSessions
    /\ orbitRepaired_orbitProtocol_peersById'
      := orbitRepaired_orbitProtocol_nextPeersById
    /\ orbitRepaired_orbitProtocol_clients'
      := orbitRepaired_orbitProtocol_nextClients
    /\ orbitRepaired_orbitProtocol_media'
      := orbitRepaired_orbitProtocol_nextMedia
    /\ orbitRepaired_orbitProtocol_pushEvents'
      := (orbitRepaired_orbitProtocol_pushEvents
        \union orbitRepaired_orbitProtocol_webPushes)
        \union orbitRepaired_orbitProtocol_localPushes
    /\ orbitRepaired_orbitProtocol_roomMessages'
      := orbitRepaired_orbitProtocol_roomMessages
    /\ orbitRepaired_orbitProtocol_hibernatedCount'
      := orbitRepaired_orbitProtocol_hibernatedCount
    /\ orbitRepaired_orbitProtocol_wireOffers'
      := orbitRepaired_orbitProtocol_wireOffers
    /\ orbitRepaired_orbitProtocol_nearbyDeliveries'
      := orbitRepaired_orbitProtocol_nearbyDeliveries
    /\ orbitRepaired_orbitProtocol_signalRelays'
      := orbitRepaired_orbitProtocol_signalRelays
    /\ orbitRepaired_orbitProtocol_staleOfferApplied'
      := orbitRepaired_orbitProtocol_staleOfferApplied
    /\ orbitRepaired_orbitProtocol_act'
      := [kind |->
          IF orbitRepaired_orbitProtocol_isTakeover
          THEN "reconnectTakeover"
          ELSE "connectAndHello",
        actor |-> orbitRepaired_orbitProtocol_p_649,
        target |-> "",
        detail |-> (orbitRepaired_orbitProtocol_c)["localZone"]]

(*
  @type: ((Int) => Bool);
*)
orbitRepaired_orbitProtocol_serverDropSocket(orbitRepaired_orbitProtocol_s_956) ==
  orbitRepaired_orbitProtocol_s_956
      \in DOMAIN orbitRepaired_orbitProtocol_sessions
    /\ (LET (*
      @type: (() => { epoch: Int, owner: Str, zone: Str });
    *)
    orbitRepaired_orbitProtocol_sess ==
      orbitRepaired_orbitProtocol_sessions[orbitRepaired_orbitProtocol_s_956]
    IN
    LET (*
      @type: (() => Str);
    *)
    orbitRepaired_orbitProtocol_owner ==
      (orbitRepaired_orbitProtocol_sess)["owner"]
    IN
    LET (*
      @type: (() => (Int -> { epoch: Int, owner: Str, zone: Str }));
    *)
    orbitRepaired_orbitProtocol_nextSessions ==
      [
        orbitRepaired_orbitProtocol_k_772 \in
          DOMAIN orbitRepaired_orbitProtocol_sessions
            \ {orbitRepaired_orbitProtocol_s_956} |->
          orbitRepaired_orbitProtocol_sessions[
            orbitRepaired_orbitProtocol_k_772
          ]
      ]
    IN
    LET (*
      @type: (() => (Str -> Int));
    *)
    orbitRepaired_orbitProtocol_nextPeersById ==
      IF orbitRepaired_orbitProtocol_owner /= ""
        /\ orbitRepaired_orbitProtocol_peersById[
          (orbitRepaired_orbitProtocol_owner)
        ]
          = orbitRepaired_orbitProtocol_s_956
      THEN LET (*
        @type: (() => (Str -> Int));
      *)
      __quint_var9 == orbitRepaired_orbitProtocol_peersById
      IN
      LET (*@type: (() => Set(Str)); *) __quint_var10 == DOMAIN __quint_var9 IN
      [
        __quint_var11 \in
          {(orbitRepaired_orbitProtocol_owner)} \union __quint_var10 |->
          IF __quint_var11 = orbitRepaired_orbitProtocol_owner
          THEN 0
          ELSE (__quint_var9)[__quint_var11]
      ]
      ELSE orbitRepaired_orbitProtocol_peersById
    IN
    orbitRepaired_orbitProtocol_sessions'
        := orbitRepaired_orbitProtocol_nextSessions
      /\ orbitRepaired_orbitProtocol_peersById'
        := orbitRepaired_orbitProtocol_nextPeersById
      /\ orbitRepaired_orbitProtocol_clients'
        := [
          orbitRepaired_orbitProtocol_q_844 \in
            orbitRepaired_orbitProtocol_PEERS |->
            LET (*
              @type: (() => { avatarDirty: Bool, backgrounded: Bool, connEpoch: Int, knownPeers: Set(Str), localZone: Str, pushSubscribed: Bool, rtcReady: Bool, sock: Int, wsStatus: Str });
            *)
            orbitRepaired_orbitProtocol_cq ==
              orbitRepaired_orbitProtocol_clients[
                orbitRepaired_orbitProtocol_q_844
              ]
            IN
            IF orbitRepaired_orbitProtocol_q_844
                = orbitRepaired_orbitProtocol_owner
              /\ (orbitRepaired_orbitProtocol_cq)["sock"]
                = orbitRepaired_orbitProtocol_s_956
            THEN [
              [
                [
                  (orbitRepaired_orbitProtocol_cq) EXCEPT
                    !["wsStatus"] = "offline"
                ] EXCEPT
                  !["sock"] = 0
              ] EXCEPT
                !["knownPeers"] = {}
            ]
            ELSE IF orbitRepaired_orbitProtocol_owner /= ""
              /\ (orbitRepaired_orbitProtocol_cq)["wsStatus"] = "live"
            THEN [
              (orbitRepaired_orbitProtocol_cq) EXCEPT
                !["knownPeers"] =
                  (orbitRepaired_orbitProtocol_cq)["knownPeers"]
                    \ {(orbitRepaired_orbitProtocol_owner)}
            ]
            ELSE orbitRepaired_orbitProtocol_cq
        ]
      /\ orbitRepaired_orbitProtocol_media'
        := [
          orbitRepaired_orbitProtocol_pair_908 \in
            orbitRepaired_orbitProtocol_allPairs |->
            LET (*
              @type: (() => { offerEpoch: Int, pendingOfferEpoch: Int, state: Str });
            *)
            orbitRepaired_orbitProtocol_m ==
              orbitRepaired_orbitProtocol_media[
                orbitRepaired_orbitProtocol_pair_908
              ]
            IN
            IF orbitRepaired_orbitProtocol_pair_908[1]
                = orbitRepaired_orbitProtocol_owner
              /\ orbitRepaired_orbitProtocol_clients[
                (orbitRepaired_orbitProtocol_owner)
              ][
                "sock"
              ]
                = orbitRepaired_orbitProtocol_s_956
            THEN [state |-> "none", offerEpoch |-> 0, pendingOfferEpoch |-> 0]
            ELSE IF orbitRepaired_orbitProtocol_pair_908[2]
              = orbitRepaired_orbitProtocol_owner
            THEN LET (*
              @type: (() => Bool);
            *)
            orbitRepaired_orbitProtocol_hadPc ==
              (orbitRepaired_orbitProtocol_m)["state"] /= "none"
            IN
            LET (*
              @type: (() => Bool);
            *)
            orbitRepaired_orbitProtocol_clearPending ==
              orbitRepaired_orbitProtocol_hadPc
                \/ orbitRepaired_orbitProtocol_hasFix("clearPendingOnLeave")
            IN
            [state |-> "none",
              offerEpoch |-> 0,
              pendingOfferEpoch |->
                IF orbitRepaired_orbitProtocol_clearPending
                THEN 0
                ELSE (orbitRepaired_orbitProtocol_m)["pendingOfferEpoch"]]
            ELSE orbitRepaired_orbitProtocol_m
        ]
      /\ orbitRepaired_orbitProtocol_nextSock'
        := orbitRepaired_orbitProtocol_nextSock
      /\ orbitRepaired_orbitProtocol_nextEventId'
        := orbitRepaired_orbitProtocol_nextEventId
      /\ orbitRepaired_orbitProtocol_roomMessages'
        := orbitRepaired_orbitProtocol_roomMessages
      /\ orbitRepaired_orbitProtocol_hibernatedCount'
        := orbitRepaired_orbitProtocol_hibernatedCount
      /\ orbitRepaired_orbitProtocol_wireOffers'
        := orbitRepaired_orbitProtocol_wireOffers
      /\ orbitRepaired_orbitProtocol_nearbyDeliveries'
        := orbitRepaired_orbitProtocol_nearbyDeliveries
      /\ orbitRepaired_orbitProtocol_signalRelays'
        := orbitRepaired_orbitProtocol_signalRelays
      /\ orbitRepaired_orbitProtocol_pushEvents'
        := orbitRepaired_orbitProtocol_pushEvents
      /\ orbitRepaired_orbitProtocol_staleOfferApplied'
        := orbitRepaired_orbitProtocol_staleOfferApplied
      /\ orbitRepaired_orbitProtocol_act'
        := [kind |-> "serverDropSocket",
          actor |-> orbitRepaired_orbitProtocol_owner,
          target |-> "",
          detail |-> "close"])

(*
  @type: ((Str, Str) => Bool);
*)
orbitRepaired_orbitProtocol_moveLocal(orbitRepaired_orbitProtocol_p_1157, orbitRepaired_orbitProtocol_z_1157) ==
  LET (*
    @type: (() => { avatarDirty: Bool, backgrounded: Bool, connEpoch: Int, knownPeers: Set(Str), localZone: Str, pushSubscribed: Bool, rtcReady: Bool, sock: Int, wsStatus: Str });
  *)
  orbitRepaired_orbitProtocol_c ==
    orbitRepaired_orbitProtocol_clients[orbitRepaired_orbitProtocol_p_1157]
  IN
  (orbitRepaired_orbitProtocol_c)["localZone"]
      /= orbitRepaired_orbitProtocol_z_1157
    /\ orbitRepaired_orbitProtocol_clients'
      := (LET (*
        @type: (() => (Str -> { avatarDirty: Bool, backgrounded: Bool, connEpoch: Int, knownPeers: Set(Str), localZone: Str, pushSubscribed: Bool, rtcReady: Bool, sock: Int, wsStatus: Str }));
      *)
      __quint_var12 == orbitRepaired_orbitProtocol_clients
      IN
      LET (*@type: (() => Set(Str)); *) __quint_var13 == DOMAIN __quint_var12 IN
      [
        __quint_var14 \in
          {orbitRepaired_orbitProtocol_p_1157} \union __quint_var13 |->
          IF __quint_var14 = orbitRepaired_orbitProtocol_p_1157
          THEN [
            [
              (orbitRepaired_orbitProtocol_c) EXCEPT
                !["localZone"] = orbitRepaired_orbitProtocol_z_1157
            ] EXCEPT
              !["avatarDirty"] =
                (orbitRepaired_orbitProtocol_c)["wsStatus"] = "live"
          ]
          ELSE (__quint_var12)[__quint_var14]
      ])
    /\ orbitRepaired_orbitProtocol_media'
      := [
        orbitRepaired_orbitProtocol_pair_1107 \in
          orbitRepaired_orbitProtocol_allPairs |->
          IF orbitRepaired_orbitProtocol_pair_1107[1]
              = orbitRepaired_orbitProtocol_p_1157
            /\ ~(orbitRepaired_orbitProtocol_canHear(orbitRepaired_orbitProtocol_z_1157,
            (orbitRepaired_orbitProtocol_serverZoneOf(orbitRepaired_orbitProtocol_pair_1107[
              2
            ]))))
          THEN [state |-> "none", offerEpoch |-> 0, pendingOfferEpoch |-> 0]
          ELSE orbitRepaired_orbitProtocol_media[
            orbitRepaired_orbitProtocol_pair_1107
          ]
      ]
    /\ orbitRepaired_orbitProtocol_nextSock'
      := orbitRepaired_orbitProtocol_nextSock
    /\ orbitRepaired_orbitProtocol_nextEventId'
      := orbitRepaired_orbitProtocol_nextEventId
    /\ orbitRepaired_orbitProtocol_sessions'
      := orbitRepaired_orbitProtocol_sessions
    /\ orbitRepaired_orbitProtocol_peersById'
      := orbitRepaired_orbitProtocol_peersById
    /\ orbitRepaired_orbitProtocol_roomMessages'
      := orbitRepaired_orbitProtocol_roomMessages
    /\ orbitRepaired_orbitProtocol_hibernatedCount'
      := orbitRepaired_orbitProtocol_hibernatedCount
    /\ orbitRepaired_orbitProtocol_wireOffers'
      := orbitRepaired_orbitProtocol_wireOffers
    /\ orbitRepaired_orbitProtocol_nearbyDeliveries'
      := orbitRepaired_orbitProtocol_nearbyDeliveries
    /\ orbitRepaired_orbitProtocol_signalRelays'
      := orbitRepaired_orbitProtocol_signalRelays
    /\ orbitRepaired_orbitProtocol_pushEvents'
      := orbitRepaired_orbitProtocol_pushEvents
    /\ orbitRepaired_orbitProtocol_staleOfferApplied'
      := orbitRepaired_orbitProtocol_staleOfferApplied
    /\ orbitRepaired_orbitProtocol_act'
      := [kind |-> "moveLocal",
        actor |-> orbitRepaired_orbitProtocol_p_1157,
        target |-> "",
        detail |-> orbitRepaired_orbitProtocol_z_1157]

(*
  @type: ((Str) => Bool);
*)
orbitRepaired_orbitProtocol_sendNearbyChat(orbitRepaired_orbitProtocol_p_1606) ==
  LET (*
    @type: (() => { avatarDirty: Bool, backgrounded: Bool, connEpoch: Int, knownPeers: Set(Str), localZone: Str, pushSubscribed: Bool, rtcReady: Bool, sock: Int, wsStatus: Str });
  *)
  orbitRepaired_orbitProtocol_c ==
    orbitRepaired_orbitProtocol_clients[orbitRepaired_orbitProtocol_p_1606]
  IN
  (orbitRepaired_orbitProtocol_c)["wsStatus"] = "live"
    /\ (orbitRepaired_orbitProtocol_c)["sock"]
      \in DOMAIN orbitRepaired_orbitProtocol_sessions
    /\ (LET (*
      @type: (() => Int);
    *)
    orbitRepaired_orbitProtocol_eid == orbitRepaired_orbitProtocol_nextEventId
    IN
    LET (*
      @type: (() => { epoch: Int, owner: Str, zone: Str });
    *)
    orbitRepaired_orbitProtocol_s ==
      orbitRepaired_orbitProtocol_sessions[
        (orbitRepaired_orbitProtocol_c)["sock"]
      ]
    IN
    LET (*
      @type: (() => Str);
    *)
    orbitRepaired_orbitProtocol_effectiveSenderServerZone ==
      IF orbitRepaired_orbitProtocol_hasFix("flushAvatarBeforeNearby")
      THEN (orbitRepaired_orbitProtocol_c)["localZone"]
      ELSE (orbitRepaired_orbitProtocol_s)["zone"]
    IN
    LET (*
      @type: (() => (Int -> { epoch: Int, owner: Str, zone: Str }));
    *)
    orbitRepaired_orbitProtocol_nextSessions ==
      IF orbitRepaired_orbitProtocol_hasFix("flushAvatarBeforeNearby")
      THEN LET (*
        @type: (() => (Int -> { epoch: Int, owner: Str, zone: Str }));
      *)
      __quint_var27 == orbitRepaired_orbitProtocol_sessions
      IN
      LET (*@type: (() => Set(Int)); *) __quint_var28 == DOMAIN __quint_var27 IN
      [
        __quint_var29 \in
          {(orbitRepaired_orbitProtocol_c)["sock"]} \union __quint_var28 |->
          IF __quint_var29 = (orbitRepaired_orbitProtocol_c)["sock"]
          THEN [
            (orbitRepaired_orbitProtocol_s) EXCEPT
              !["zone"] = (orbitRepaired_orbitProtocol_c)["localZone"]
          ]
          ELSE (__quint_var27)[__quint_var29]
      ]
      ELSE orbitRepaired_orbitProtocol_sessions
    IN
    LET (*
      @type: (() => (Str -> { avatarDirty: Bool, backgrounded: Bool, connEpoch: Int, knownPeers: Set(Str), localZone: Str, pushSubscribed: Bool, rtcReady: Bool, sock: Int, wsStatus: Str }));
    *)
    orbitRepaired_orbitProtocol_nextClients ==
      IF orbitRepaired_orbitProtocol_hasFix("flushAvatarBeforeNearby")
      THEN LET (*
        @type: (() => (Str -> { avatarDirty: Bool, backgrounded: Bool, connEpoch: Int, knownPeers: Set(Str), localZone: Str, pushSubscribed: Bool, rtcReady: Bool, sock: Int, wsStatus: Str }));
      *)
      __quint_var30 == orbitRepaired_orbitProtocol_clients
      IN
      LET (*@type: (() => Set(Str)); *) __quint_var31 == DOMAIN __quint_var30 IN
      [
        __quint_var32 \in
          {orbitRepaired_orbitProtocol_p_1606} \union __quint_var31 |->
          IF __quint_var32 = orbitRepaired_orbitProtocol_p_1606
          THEN [
            (orbitRepaired_orbitProtocol_c) EXCEPT
              !["avatarDirty"] = FALSE
          ]
          ELSE (__quint_var30)[__quint_var32]
      ]
      ELSE orbitRepaired_orbitProtocol_clients
    IN
    LET (*
      @type: (() => Set(Str));
    *)
    orbitRepaired_orbitProtocol_recipients ==
      {
        orbitRepaired_orbitProtocol_q_1515 \in orbitRepaired_orbitProtocol_PEERS:
          LET (*
            @type: (() => { avatarDirty: Bool, backgrounded: Bool, connEpoch: Int, knownPeers: Set(Str), localZone: Str, pushSubscribed: Bool, rtcReady: Bool, sock: Int, wsStatus: Str });
          *)
          orbitRepaired_orbitProtocol_cq ==
            (orbitRepaired_orbitProtocol_nextClients)[
              orbitRepaired_orbitProtocol_q_1515
            ]
          IN
          LET (*
            @type: (() => Int);
          *)
          orbitRepaired_orbitProtocol_sq ==
            orbitRepaired_orbitProtocol_peersById[
              orbitRepaired_orbitProtocol_q_1515
            ]
          IN
          (((orbitRepaired_orbitProtocol_q_1515
                    /= orbitRepaired_orbitProtocol_p_1606
                  /\ (orbitRepaired_orbitProtocol_cq)["wsStatus"] = "live")
                /\ orbitRepaired_orbitProtocol_sq /= 0)
              /\ orbitRepaired_orbitProtocol_canHear((orbitRepaired_orbitProtocol_effectiveSenderServerZone),
              (orbitRepaired_orbitProtocol_nextSessions)[
                (orbitRepaired_orbitProtocol_sq)
              ][
                "zone"
              ]))
            /\ (~(orbitRepaired_orbitProtocol_hasFix("flushAvatarBeforeNearby"))
              \/ orbitRepaired_orbitProtocol_canHear((orbitRepaired_orbitProtocol_c)[
                "localZone"
              ], (orbitRepaired_orbitProtocol_cq)["localZone"]))
      }
    IN
    LET (*
      @type: (() => Set({ eventId: Int, receiver: Str, receiverLocalZoneAtRecv: Str, sender: Str, senderLocalZoneAtSend: Str }));
    *)
    orbitRepaired_orbitProtocol_deliveries ==
      {
        ([eventId |-> orbitRepaired_orbitProtocol_eid,
          sender |-> orbitRepaired_orbitProtocol_p_1606,
          receiver |-> orbitRepaired_orbitProtocol_q_1537,
          senderLocalZoneAtSend |-> (orbitRepaired_orbitProtocol_c)["localZone"],
          receiverLocalZoneAtRecv |->
            (orbitRepaired_orbitProtocol_nextClients)[
              orbitRepaired_orbitProtocol_q_1537
            ][
              "localZone"
            ]]):
          orbitRepaired_orbitProtocol_q_1537 \in
            orbitRepaired_orbitProtocol_recipients
      }
    IN
    orbitRepaired_orbitProtocol_nextEventId'
        := orbitRepaired_orbitProtocol_nextEventId + 1
      /\ orbitRepaired_orbitProtocol_sessions'
        := orbitRepaired_orbitProtocol_nextSessions
      /\ orbitRepaired_orbitProtocol_clients'
        := orbitRepaired_orbitProtocol_nextClients
      /\ orbitRepaired_orbitProtocol_nearbyDeliveries'
        := orbitRepaired_orbitProtocol_nearbyDeliveries
          \union orbitRepaired_orbitProtocol_deliveries
      /\ orbitRepaired_orbitProtocol_nextSock'
        := orbitRepaired_orbitProtocol_nextSock
      /\ orbitRepaired_orbitProtocol_peersById'
        := orbitRepaired_orbitProtocol_peersById
      /\ orbitRepaired_orbitProtocol_roomMessages'
        := orbitRepaired_orbitProtocol_roomMessages
      /\ orbitRepaired_orbitProtocol_hibernatedCount'
        := orbitRepaired_orbitProtocol_hibernatedCount
      /\ orbitRepaired_orbitProtocol_media' := orbitRepaired_orbitProtocol_media
      /\ orbitRepaired_orbitProtocol_wireOffers'
        := orbitRepaired_orbitProtocol_wireOffers
      /\ orbitRepaired_orbitProtocol_signalRelays'
        := orbitRepaired_orbitProtocol_signalRelays
      /\ orbitRepaired_orbitProtocol_pushEvents'
        := orbitRepaired_orbitProtocol_pushEvents
      /\ orbitRepaired_orbitProtocol_staleOfferApplied'
        := orbitRepaired_orbitProtocol_staleOfferApplied
      /\ orbitRepaired_orbitProtocol_act'
        := [kind |-> "sendNearbyChat",
          actor |-> orbitRepaired_orbitProtocol_p_1606,
          target |-> "",
          detail |-> (orbitRepaired_orbitProtocol_c)["localZone"]])

(*
  @type: ((Str) => Bool);
*)
orbitRepaired_orbitProtocol_sendRoomChat(orbitRepaired_orbitProtocol_p_1778) ==
  LET (*
    @type: (() => { avatarDirty: Bool, backgrounded: Bool, connEpoch: Int, knownPeers: Set(Str), localZone: Str, pushSubscribed: Bool, rtcReady: Bool, sock: Int, wsStatus: Str });
  *)
  orbitRepaired_orbitProtocol_c ==
    orbitRepaired_orbitProtocol_clients[orbitRepaired_orbitProtocol_p_1778]
  IN
  LET (*
    @type: (() => Int);
  *)
  orbitRepaired_orbitProtocol_eid == orbitRepaired_orbitProtocol_nextEventId
  IN
  LET (*
    @type: (() => Set({ eventId: Int, kind: Str, source: Str, tag: Str, target: Str, wasReconnect: Bool }));
  *)
  orbitRepaired_orbitProtocol_webPushes ==
    {
      ([eventId |-> orbitRepaired_orbitProtocol_eid,
        target |-> orbitRepaired_orbitProtocol_q_1654,
        kind |-> "chat",
        source |-> "webpush",
        tag |->
          IF orbitRepaired_orbitProtocol_hasFix("dedupDesktopPush")
          THEN "chat-shared"
          ELSE "chat-server-ts",
        wasReconnect |-> FALSE]):
        orbitRepaired_orbitProtocol_q_1654 \in
          {
            orbitRepaired_orbitProtocol_q_1634 \in
              orbitRepaired_orbitProtocol_PEERS:
              (orbitRepaired_orbitProtocol_q_1634
                    /= orbitRepaired_orbitProtocol_p_1778
                  /\ orbitRepaired_orbitProtocol_clients[
                    orbitRepaired_orbitProtocol_q_1634
                  ][
                    "pushSubscribed"
                  ])
                /\ orbitRepaired_orbitProtocol_clients[
                  orbitRepaired_orbitProtocol_q_1634
                ][
                  "backgrounded"
                ]
          }
    }
  IN
  LET (*
    @type: (() => Set({ eventId: Int, kind: Str, source: Str, tag: Str, target: Str, wasReconnect: Bool }));
  *)
  orbitRepaired_orbitProtocol_localPushes ==
    {
      ([eventId |-> orbitRepaired_orbitProtocol_eid,
        target |-> orbitRepaired_orbitProtocol_q_1696,
        kind |-> "chat",
        source |-> "local",
        tag |->
          IF orbitRepaired_orbitProtocol_hasFix("dedupDesktopPush")
          THEN "chat-shared"
          ELSE "chat-client-ts",
        wasReconnect |-> FALSE]):
        orbitRepaired_orbitProtocol_q_1696 \in
          {
            orbitRepaired_orbitProtocol_q_1676 \in
              orbitRepaired_orbitProtocol_PEERS:
              (orbitRepaired_orbitProtocol_q_1676
                    /= orbitRepaired_orbitProtocol_p_1778
                  /\ orbitRepaired_orbitProtocol_clients[
                    orbitRepaired_orbitProtocol_q_1676
                  ][
                    "wsStatus"
                  ]
                    = "live")
                /\ orbitRepaired_orbitProtocol_clients[
                  orbitRepaired_orbitProtocol_q_1676
                ][
                  "backgrounded"
                ]
          }
    }
  IN
  (orbitRepaired_orbitProtocol_c)["wsStatus"] = "live"
    /\ (orbitRepaired_orbitProtocol_c)["sock"]
      \in DOMAIN orbitRepaired_orbitProtocol_sessions
    /\ orbitRepaired_orbitProtocol_nextEventId'
      := orbitRepaired_orbitProtocol_nextEventId + 1
    /\ orbitRepaired_orbitProtocol_roomMessages'
      := (IF orbitRepaired_orbitProtocol_roomMessages < 100
      THEN orbitRepaired_orbitProtocol_roomMessages + 1
      ELSE 100)
    /\ orbitRepaired_orbitProtocol_hibernatedCount'
      := orbitRepaired_orbitProtocol_hibernatedCount
    /\ orbitRepaired_orbitProtocol_pushEvents'
      := (orbitRepaired_orbitProtocol_pushEvents
        \union orbitRepaired_orbitProtocol_webPushes)
        \union orbitRepaired_orbitProtocol_localPushes
    /\ orbitRepaired_orbitProtocol_nextSock'
      := orbitRepaired_orbitProtocol_nextSock
    /\ orbitRepaired_orbitProtocol_sessions'
      := orbitRepaired_orbitProtocol_sessions
    /\ orbitRepaired_orbitProtocol_peersById'
      := orbitRepaired_orbitProtocol_peersById
    /\ orbitRepaired_orbitProtocol_clients'
      := orbitRepaired_orbitProtocol_clients
    /\ orbitRepaired_orbitProtocol_media' := orbitRepaired_orbitProtocol_media
    /\ orbitRepaired_orbitProtocol_wireOffers'
      := orbitRepaired_orbitProtocol_wireOffers
    /\ orbitRepaired_orbitProtocol_nearbyDeliveries'
      := orbitRepaired_orbitProtocol_nearbyDeliveries
    /\ orbitRepaired_orbitProtocol_signalRelays'
      := orbitRepaired_orbitProtocol_signalRelays
    /\ orbitRepaired_orbitProtocol_staleOfferApplied'
      := orbitRepaired_orbitProtocol_staleOfferApplied
    /\ orbitRepaired_orbitProtocol_act'
      := [kind |-> "sendRoomChat",
        actor |-> orbitRepaired_orbitProtocol_p_1778,
        target |-> "",
        detail |-> "room"]

(*
  @type: ((Str, Str) => Bool);
*)
orbitRepaired_orbitProtocol_initiatorSendOffer(orbitRepaired_orbitProtocol_a_1948,
orbitRepaired_orbitProtocol_b_1948) ==
  LET (*
    @type: (() => { avatarDirty: Bool, backgrounded: Bool, connEpoch: Int, knownPeers: Set(Str), localZone: Str, pushSubscribed: Bool, rtcReady: Bool, sock: Int, wsStatus: Str });
  *)
  orbitRepaired_orbitProtocol_ca ==
    orbitRepaired_orbitProtocol_clients[orbitRepaired_orbitProtocol_a_1948]
  IN
  LET (*
    @type: (() => { avatarDirty: Bool, backgrounded: Bool, connEpoch: Int, knownPeers: Set(Str), localZone: Str, pushSubscribed: Bool, rtcReady: Bool, sock: Int, wsStatus: Str });
  *)
  orbitRepaired_orbitProtocol_cb ==
    orbitRepaired_orbitProtocol_clients[orbitRepaired_orbitProtocol_b_1948]
  IN
  LET (*
    @type: (() => { offerEpoch: Int, pendingOfferEpoch: Int, state: Str });
  *)
  orbitRepaired_orbitProtocol_ma ==
    orbitRepaired_orbitProtocol_media[
      <<orbitRepaired_orbitProtocol_a_1948, orbitRepaired_orbitProtocol_b_1948>>
    ]
  IN
  LET (*
    @type: (() => Str);
  *)
  orbitRepaired_orbitProtocol_srvZa ==
    orbitRepaired_orbitProtocol_serverZoneOf(orbitRepaired_orbitProtocol_a_1948)
  IN
  LET (*
    @type: (() => Str);
  *)
  orbitRepaired_orbitProtocol_srvZb ==
    orbitRepaired_orbitProtocol_serverZoneOf(orbitRepaired_orbitProtocol_b_1948)
  IN
  LET (*
    @type: (() => Bool);
  *)
  orbitRepaired_orbitProtocol_serverAllows ==
    (orbitRepaired_orbitProtocol_serverHasPeer(orbitRepaired_orbitProtocol_a_1948)
        /\ orbitRepaired_orbitProtocol_serverHasPeer(orbitRepaired_orbitProtocol_b_1948))
      /\ (~(orbitRepaired_orbitProtocol_hasFix("serverGateSignal"))
        \/ orbitRepaired_orbitProtocol_canHear((orbitRepaired_orbitProtocol_srvZa),
        (orbitRepaired_orbitProtocol_srvZb)))
  IN
  orbitRepaired_orbitProtocol_a_1948 /= orbitRepaired_orbitProtocol_b_1948
    /\ orbitRepaired_orbitProtocol_isInitiator(orbitRepaired_orbitProtocol_a_1948,
    orbitRepaired_orbitProtocol_b_1948)
    /\ (orbitRepaired_orbitProtocol_ca)["wsStatus"] = "live"
    /\ (orbitRepaired_orbitProtocol_ca)["rtcReady"]
    /\ orbitRepaired_orbitProtocol_b_1948
      \in (orbitRepaired_orbitProtocol_ca)["knownPeers"]
    /\ orbitRepaired_orbitProtocol_canHear((orbitRepaired_orbitProtocol_ca)[
      "localZone"
    ], (orbitRepaired_orbitProtocol_srvZb))
    /\ (orbitRepaired_orbitProtocol_ma)["state"] = "none"
    /\ orbitRepaired_orbitProtocol_media'
      := (LET (*
        @type: (() => (<<Str, Str>> -> { offerEpoch: Int, pendingOfferEpoch: Int, state: Str }));
      *)
      __quint_var33 == orbitRepaired_orbitProtocol_media
      IN
      LET (*
        @type: (() => Set(<<Str, Str>>));
      *)
      __quint_var34 == DOMAIN __quint_var33
      IN
      [
        __quint_var35 \in
          {<<
            orbitRepaired_orbitProtocol_a_1948, orbitRepaired_orbitProtocol_b_1948
          >>}
            \union __quint_var34 |->
          IF __quint_var35
            = <<
              orbitRepaired_orbitProtocol_a_1948, orbitRepaired_orbitProtocol_b_1948
            >>
          THEN [
            [
              (orbitRepaired_orbitProtocol_ma) EXCEPT
                !["state"] = "offer_sent"
            ] EXCEPT
              !["offerEpoch"] = (orbitRepaired_orbitProtocol_ca)["connEpoch"]
          ]
          ELSE (__quint_var33)[__quint_var35]
      ])
    /\ orbitRepaired_orbitProtocol_wireOffers'
      := (IF orbitRepaired_orbitProtocol_serverAllows
      THEN orbitRepaired_orbitProtocol_wireOffers
        \union {[fromPeer |-> orbitRepaired_orbitProtocol_a_1948,
          toPeer |-> orbitRepaired_orbitProtocol_b_1948,
          epoch |-> (orbitRepaired_orbitProtocol_ca)["connEpoch"]]}
      ELSE orbitRepaired_orbitProtocol_wireOffers)
    /\ orbitRepaired_orbitProtocol_signalRelays'
      := (IF orbitRepaired_orbitProtocol_serverAllows
      THEN orbitRepaired_orbitProtocol_signalRelays
        \union {[fromPeer |-> orbitRepaired_orbitProtocol_a_1948,
          toPeer |-> orbitRepaired_orbitProtocol_b_1948,
          fromServerZone |-> orbitRepaired_orbitProtocol_srvZa,
          toServerZone |-> orbitRepaired_orbitProtocol_srvZb]}
      ELSE orbitRepaired_orbitProtocol_signalRelays)
    /\ orbitRepaired_orbitProtocol_nextSock'
      := orbitRepaired_orbitProtocol_nextSock
    /\ orbitRepaired_orbitProtocol_nextEventId'
      := orbitRepaired_orbitProtocol_nextEventId
    /\ orbitRepaired_orbitProtocol_sessions'
      := orbitRepaired_orbitProtocol_sessions
    /\ orbitRepaired_orbitProtocol_peersById'
      := orbitRepaired_orbitProtocol_peersById
    /\ orbitRepaired_orbitProtocol_roomMessages'
      := orbitRepaired_orbitProtocol_roomMessages
    /\ orbitRepaired_orbitProtocol_hibernatedCount'
      := orbitRepaired_orbitProtocol_hibernatedCount
    /\ orbitRepaired_orbitProtocol_clients'
      := orbitRepaired_orbitProtocol_clients
    /\ orbitRepaired_orbitProtocol_nearbyDeliveries'
      := orbitRepaired_orbitProtocol_nearbyDeliveries
    /\ orbitRepaired_orbitProtocol_pushEvents'
      := orbitRepaired_orbitProtocol_pushEvents
    /\ orbitRepaired_orbitProtocol_staleOfferApplied'
      := orbitRepaired_orbitProtocol_staleOfferApplied
    /\ orbitRepaired_orbitProtocol_act'
      := [kind |-> "initiatorSendOffer",
        actor |-> orbitRepaired_orbitProtocol_a_1948,
        target |-> orbitRepaired_orbitProtocol_b_1948,
        detail |-> (orbitRepaired_orbitProtocol_ca)["localZone"]]

(*
  @type: ((Str, Str, Int) => Bool);
*)
orbitRepaired_orbitProtocol_politeReceiveOffer(orbitRepaired_orbitProtocol_b_2147,
orbitRepaired_orbitProtocol_a_2147, orbitRepaired_orbitProtocol_offerEp_2147) ==
  LET (*
    @type: (() => { avatarDirty: Bool, backgrounded: Bool, connEpoch: Int, knownPeers: Set(Str), localZone: Str, pushSubscribed: Bool, rtcReady: Bool, sock: Int, wsStatus: Str });
  *)
  orbitRepaired_orbitProtocol_cb ==
    orbitRepaired_orbitProtocol_clients[orbitRepaired_orbitProtocol_b_2147]
  IN
  LET (*
    @type: (() => { offerEpoch: Int, pendingOfferEpoch: Int, state: Str });
  *)
  orbitRepaired_orbitProtocol_mb ==
    orbitRepaired_orbitProtocol_media[
      <<orbitRepaired_orbitProtocol_b_2147, orbitRepaired_orbitProtocol_a_2147>>
    ]
  IN
  LET (*
    @type: (() => { offerEpoch: Int, pendingOfferEpoch: Int, state: Str });
  *)
  orbitRepaired_orbitProtocol_ma ==
    orbitRepaired_orbitProtocol_media[
      <<orbitRepaired_orbitProtocol_a_2147, orbitRepaired_orbitProtocol_b_2147>>
    ]
  IN
  LET (*
    @type: (() => Str);
  *)
  orbitRepaired_orbitProtocol_srvZa ==
    orbitRepaired_orbitProtocol_serverZoneOf(orbitRepaired_orbitProtocol_a_2147)
  IN
  LET (*
    @type: (() => { epoch: Int, fromPeer: Str, toPeer: Str });
  *)
  orbitRepaired_orbitProtocol_offerMsg ==
    [fromPeer |-> orbitRepaired_orbitProtocol_a_2147,
      toPeer |-> orbitRepaired_orbitProtocol_b_2147,
      epoch |-> orbitRepaired_orbitProtocol_offerEp_2147]
  IN
  LET (*
    @type: (() => Bool);
  *)
  orbitRepaired_orbitProtocol_inRangeAtPolite ==
    orbitRepaired_orbitProtocol_a_2147
        \in (orbitRepaired_orbitProtocol_cb)["knownPeers"]
      /\ orbitRepaired_orbitProtocol_canHear((orbitRepaired_orbitProtocol_cb)[
        "localZone"
      ], (orbitRepaired_orbitProtocol_srvZa))
  IN
  LET (*
    @type: (() => Bool);
  *)
  orbitRepaired_orbitProtocol_canApplyNow ==
    (orbitRepaired_orbitProtocol_cb)["rtcReady"]
      /\ orbitRepaired_orbitProtocol_inRangeAtPolite
  IN
  LET (*
    @type: (() => Bool);
  *)
  orbitRepaired_orbitProtocol_isStale ==
    orbitRepaired_orbitProtocol_offerEp_2147
      < orbitRepaired_orbitProtocol_clients[orbitRepaired_orbitProtocol_a_2147][
        "connEpoch"
      ]
  IN
  orbitRepaired_orbitProtocol_offerMsg
      \in orbitRepaired_orbitProtocol_wireOffers
    /\ (orbitRepaired_orbitProtocol_cb)["wsStatus"] = "live"
    /\ orbitRepaired_orbitProtocol_wireOffers'
      := orbitRepaired_orbitProtocol_wireOffers
        \ {(orbitRepaired_orbitProtocol_offerMsg)}
    /\ (IF orbitRepaired_orbitProtocol_hasFix("clearPendingOnLeave")
      /\ orbitRepaired_orbitProtocol_isStale
    THEN orbitRepaired_orbitProtocol_media' := orbitRepaired_orbitProtocol_media
      /\ orbitRepaired_orbitProtocol_staleOfferApplied'
        := orbitRepaired_orbitProtocol_staleOfferApplied
    ELSE IF orbitRepaired_orbitProtocol_canApplyNow
    THEN orbitRepaired_orbitProtocol_media'
        := (LET (*
          @type: (() => (<<Str, Str>> -> { offerEpoch: Int, pendingOfferEpoch: Int, state: Str }));
        *)
        __quint_var39 ==
          LET (*
            @type: (() => (<<Str, Str>> -> { offerEpoch: Int, pendingOfferEpoch: Int, state: Str }));
          *)
          __quint_var36 == orbitRepaired_orbitProtocol_media
          IN
          LET (*
            @type: (() => Set(<<Str, Str>>));
          *)
          __quint_var37 == DOMAIN __quint_var36
          IN
          [
            __quint_var38 \in
              {<<
                orbitRepaired_orbitProtocol_b_2147, orbitRepaired_orbitProtocol_a_2147
              >>}
                \union __quint_var37 |->
              IF __quint_var38
                = <<
                  orbitRepaired_orbitProtocol_b_2147, orbitRepaired_orbitProtocol_a_2147
                >>
              THEN [state |-> "connected",
                offerEpoch |-> orbitRepaired_orbitProtocol_offerEp_2147,
                pendingOfferEpoch |-> 0]
              ELSE (__quint_var36)[__quint_var38]
          ]
        IN
        LET (*
          @type: (() => Set(<<Str, Str>>));
        *)
        __quint_var40 == DOMAIN __quint_var39
        IN
        [
          __quint_var41 \in
            {<<
              orbitRepaired_orbitProtocol_a_2147, orbitRepaired_orbitProtocol_b_2147
            >>}
              \union __quint_var40 |->
            IF __quint_var41
              = <<
                orbitRepaired_orbitProtocol_a_2147, orbitRepaired_orbitProtocol_b_2147
              >>
            THEN IF (orbitRepaired_orbitProtocol_ma)["state"] = "offer_sent"
              /\ (orbitRepaired_orbitProtocol_ma)["offerEpoch"]
                = orbitRepaired_orbitProtocol_offerEp_2147
            THEN [
              (orbitRepaired_orbitProtocol_ma) EXCEPT
                !["state"] = "connected"
            ]
            ELSE orbitRepaired_orbitProtocol_ma
            ELSE (__quint_var39)[__quint_var41]
        ])
      /\ orbitRepaired_orbitProtocol_staleOfferApplied'
        := (orbitRepaired_orbitProtocol_staleOfferApplied
          \/ orbitRepaired_orbitProtocol_isStale)
    ELSE orbitRepaired_orbitProtocol_media'
        := (LET (*
          @type: (() => (<<Str, Str>> -> { offerEpoch: Int, pendingOfferEpoch: Int, state: Str }));
        *)
        __quint_var42 == orbitRepaired_orbitProtocol_media
        IN
        LET (*
          @type: (() => Set(<<Str, Str>>));
        *)
        __quint_var43 == DOMAIN __quint_var42
        IN
        [
          __quint_var44 \in
            {<<
              orbitRepaired_orbitProtocol_b_2147, orbitRepaired_orbitProtocol_a_2147
            >>}
              \union __quint_var43 |->
            IF __quint_var44
              = <<
                orbitRepaired_orbitProtocol_b_2147, orbitRepaired_orbitProtocol_a_2147
              >>
            THEN [
              (orbitRepaired_orbitProtocol_mb) EXCEPT
                !["pendingOfferEpoch"] =
                  orbitRepaired_orbitProtocol_offerEp_2147
            ]
            ELSE (__quint_var42)[__quint_var44]
        ])
      /\ orbitRepaired_orbitProtocol_staleOfferApplied'
        := orbitRepaired_orbitProtocol_staleOfferApplied)
    /\ orbitRepaired_orbitProtocol_nextSock'
      := orbitRepaired_orbitProtocol_nextSock
    /\ orbitRepaired_orbitProtocol_nextEventId'
      := orbitRepaired_orbitProtocol_nextEventId
    /\ orbitRepaired_orbitProtocol_sessions'
      := orbitRepaired_orbitProtocol_sessions
    /\ orbitRepaired_orbitProtocol_peersById'
      := orbitRepaired_orbitProtocol_peersById
    /\ orbitRepaired_orbitProtocol_roomMessages'
      := orbitRepaired_orbitProtocol_roomMessages
    /\ orbitRepaired_orbitProtocol_hibernatedCount'
      := orbitRepaired_orbitProtocol_hibernatedCount
    /\ orbitRepaired_orbitProtocol_clients'
      := orbitRepaired_orbitProtocol_clients
    /\ orbitRepaired_orbitProtocol_nearbyDeliveries'
      := orbitRepaired_orbitProtocol_nearbyDeliveries
    /\ orbitRepaired_orbitProtocol_signalRelays'
      := orbitRepaired_orbitProtocol_signalRelays
    /\ orbitRepaired_orbitProtocol_pushEvents'
      := orbitRepaired_orbitProtocol_pushEvents
    /\ orbitRepaired_orbitProtocol_act'
      := [kind |-> "politeReceiveOffer",
        actor |-> orbitRepaired_orbitProtocol_b_2147,
        target |-> orbitRepaired_orbitProtocol_a_2147,
        detail |->
          IF orbitRepaired_orbitProtocol_canApplyNow
          THEN "applied"
          ELSE "queued"]

(*
  @type: ((Str, Str) => Bool);
*)
orbitRepaired_orbitProtocol_politeDrainPendingOffer(orbitRepaired_orbitProtocol_b_2325,
orbitRepaired_orbitProtocol_a_2325) ==
  LET (*
    @type: (() => { avatarDirty: Bool, backgrounded: Bool, connEpoch: Int, knownPeers: Set(Str), localZone: Str, pushSubscribed: Bool, rtcReady: Bool, sock: Int, wsStatus: Str });
  *)
  orbitRepaired_orbitProtocol_cb ==
    orbitRepaired_orbitProtocol_clients[orbitRepaired_orbitProtocol_b_2325]
  IN
  LET (*
    @type: (() => { offerEpoch: Int, pendingOfferEpoch: Int, state: Str });
  *)
  orbitRepaired_orbitProtocol_mb ==
    orbitRepaired_orbitProtocol_media[
      <<orbitRepaired_orbitProtocol_b_2325, orbitRepaired_orbitProtocol_a_2325>>
    ]
  IN
  LET (*
    @type: (() => { offerEpoch: Int, pendingOfferEpoch: Int, state: Str });
  *)
  orbitRepaired_orbitProtocol_ma ==
    orbitRepaired_orbitProtocol_media[
      <<orbitRepaired_orbitProtocol_a_2325, orbitRepaired_orbitProtocol_b_2325>>
    ]
  IN
  LET (*
    @type: (() => Str);
  *)
  orbitRepaired_orbitProtocol_srvZa ==
    orbitRepaired_orbitProtocol_serverZoneOf(orbitRepaired_orbitProtocol_a_2325)
  IN
  LET (*
    @type: (() => Int);
  *)
  orbitRepaired_orbitProtocol_ep ==
    (orbitRepaired_orbitProtocol_mb)["pendingOfferEpoch"]
  IN
  LET (*
    @type: (() => Bool);
  *)
  orbitRepaired_orbitProtocol_isStale ==
    orbitRepaired_orbitProtocol_ep
      < orbitRepaired_orbitProtocol_clients[orbitRepaired_orbitProtocol_a_2325][
        "connEpoch"
      ]
  IN
  orbitRepaired_orbitProtocol_a_2325 /= orbitRepaired_orbitProtocol_b_2325
    /\ ~(orbitRepaired_orbitProtocol_isInitiator(orbitRepaired_orbitProtocol_b_2325,
    orbitRepaired_orbitProtocol_a_2325))
    /\ (orbitRepaired_orbitProtocol_cb)["wsStatus"] = "live"
    /\ (orbitRepaired_orbitProtocol_cb)["rtcReady"]
    /\ orbitRepaired_orbitProtocol_a_2325
      \in (orbitRepaired_orbitProtocol_cb)["knownPeers"]
    /\ orbitRepaired_orbitProtocol_canHear((orbitRepaired_orbitProtocol_cb)[
      "localZone"
    ], (orbitRepaired_orbitProtocol_srvZa))
    /\ orbitRepaired_orbitProtocol_ep > 0
    /\ (IF orbitRepaired_orbitProtocol_hasFix("clearPendingOnLeave")
      /\ orbitRepaired_orbitProtocol_isStale
    THEN orbitRepaired_orbitProtocol_media'
        := (LET (*
          @type: (() => (<<Str, Str>> -> { offerEpoch: Int, pendingOfferEpoch: Int, state: Str }));
        *)
        __quint_var45 == orbitRepaired_orbitProtocol_media
        IN
        LET (*
          @type: (() => Set(<<Str, Str>>));
        *)
        __quint_var46 == DOMAIN __quint_var45
        IN
        [
          __quint_var47 \in
            {<<
              orbitRepaired_orbitProtocol_b_2325, orbitRepaired_orbitProtocol_a_2325
            >>}
              \union __quint_var46 |->
            IF __quint_var47
              = <<
                orbitRepaired_orbitProtocol_b_2325, orbitRepaired_orbitProtocol_a_2325
              >>
            THEN [
              (orbitRepaired_orbitProtocol_mb) EXCEPT
                !["pendingOfferEpoch"] = 0
            ]
            ELSE (__quint_var45)[__quint_var47]
        ])
      /\ orbitRepaired_orbitProtocol_staleOfferApplied'
        := orbitRepaired_orbitProtocol_staleOfferApplied
    ELSE orbitRepaired_orbitProtocol_media'
        := (LET (*
          @type: (() => (<<Str, Str>> -> { offerEpoch: Int, pendingOfferEpoch: Int, state: Str }));
        *)
        __quint_var51 ==
          LET (*
            @type: (() => (<<Str, Str>> -> { offerEpoch: Int, pendingOfferEpoch: Int, state: Str }));
          *)
          __quint_var48 == orbitRepaired_orbitProtocol_media
          IN
          LET (*
            @type: (() => Set(<<Str, Str>>));
          *)
          __quint_var49 == DOMAIN __quint_var48
          IN
          [
            __quint_var50 \in
              {<<
                orbitRepaired_orbitProtocol_b_2325, orbitRepaired_orbitProtocol_a_2325
              >>}
                \union __quint_var49 |->
              IF __quint_var50
                = <<
                  orbitRepaired_orbitProtocol_b_2325, orbitRepaired_orbitProtocol_a_2325
                >>
              THEN [state |-> "connected",
                offerEpoch |-> orbitRepaired_orbitProtocol_ep,
                pendingOfferEpoch |-> 0]
              ELSE (__quint_var48)[__quint_var50]
          ]
        IN
        LET (*
          @type: (() => Set(<<Str, Str>>));
        *)
        __quint_var52 == DOMAIN __quint_var51
        IN
        [
          __quint_var53 \in
            {<<
              orbitRepaired_orbitProtocol_a_2325, orbitRepaired_orbitProtocol_b_2325
            >>}
              \union __quint_var52 |->
            IF __quint_var53
              = <<
                orbitRepaired_orbitProtocol_a_2325, orbitRepaired_orbitProtocol_b_2325
              >>
            THEN IF (orbitRepaired_orbitProtocol_ma)["state"] = "offer_sent"
              /\ (orbitRepaired_orbitProtocol_ma)["offerEpoch"]
                = orbitRepaired_orbitProtocol_ep
            THEN [
              (orbitRepaired_orbitProtocol_ma) EXCEPT
                !["state"] = "connected"
            ]
            ELSE orbitRepaired_orbitProtocol_ma
            ELSE (__quint_var51)[__quint_var53]
        ])
      /\ orbitRepaired_orbitProtocol_staleOfferApplied'
        := (orbitRepaired_orbitProtocol_staleOfferApplied
          \/ orbitRepaired_orbitProtocol_isStale))
    /\ orbitRepaired_orbitProtocol_nextSock'
      := orbitRepaired_orbitProtocol_nextSock
    /\ orbitRepaired_orbitProtocol_nextEventId'
      := orbitRepaired_orbitProtocol_nextEventId
    /\ orbitRepaired_orbitProtocol_sessions'
      := orbitRepaired_orbitProtocol_sessions
    /\ orbitRepaired_orbitProtocol_peersById'
      := orbitRepaired_orbitProtocol_peersById
    /\ orbitRepaired_orbitProtocol_roomMessages'
      := orbitRepaired_orbitProtocol_roomMessages
    /\ orbitRepaired_orbitProtocol_hibernatedCount'
      := orbitRepaired_orbitProtocol_hibernatedCount
    /\ orbitRepaired_orbitProtocol_clients'
      := orbitRepaired_orbitProtocol_clients
    /\ orbitRepaired_orbitProtocol_wireOffers'
      := orbitRepaired_orbitProtocol_wireOffers
    /\ orbitRepaired_orbitProtocol_nearbyDeliveries'
      := orbitRepaired_orbitProtocol_nearbyDeliveries
    /\ orbitRepaired_orbitProtocol_signalRelays'
      := orbitRepaired_orbitProtocol_signalRelays
    /\ orbitRepaired_orbitProtocol_pushEvents'
      := orbitRepaired_orbitProtocol_pushEvents
    /\ orbitRepaired_orbitProtocol_act'
      := [kind |-> "politeDrainPendingOffer",
        actor |-> orbitRepaired_orbitProtocol_b_2325,
        target |-> orbitRepaired_orbitProtocol_a_2325,
        detail |-> "drain"]

(*
  @type: ((Str, Str) => Bool);
*)
orbitRepaired_orbitProtocol_mediaApplyError(orbitRepaired_orbitProtocol_p_2450, orbitRepaired_orbitProtocol_q_2450) ==
  LET (*
    @type: (() => { offerEpoch: Int, pendingOfferEpoch: Int, state: Str });
  *)
  orbitRepaired_orbitProtocol_mp ==
    orbitRepaired_orbitProtocol_media[
      <<orbitRepaired_orbitProtocol_p_2450, orbitRepaired_orbitProtocol_q_2450>>
    ]
  IN
  orbitRepaired_orbitProtocol_p_2450 /= orbitRepaired_orbitProtocol_q_2450
    /\ orbitRepaired_orbitProtocol_clients[orbitRepaired_orbitProtocol_p_2450][
      "wsStatus"
    ]
      = "live"
    /\ ((orbitRepaired_orbitProtocol_mp)["state"] = "offer_sent"
      \/ (orbitRepaired_orbitProtocol_mp)["state"] = "connected")
    /\ (IF orbitRepaired_orbitProtocol_hasFix("recoverMediaWedge")
    THEN orbitRepaired_orbitProtocol_media'
      := (LET (*
        @type: (() => (<<Str, Str>> -> { offerEpoch: Int, pendingOfferEpoch: Int, state: Str }));
      *)
      __quint_var57 ==
        LET (*
          @type: (() => (<<Str, Str>> -> { offerEpoch: Int, pendingOfferEpoch: Int, state: Str }));
        *)
        __quint_var54 == orbitRepaired_orbitProtocol_media
        IN
        LET (*
          @type: (() => Set(<<Str, Str>>));
        *)
        __quint_var55 == DOMAIN __quint_var54
        IN
        [
          __quint_var56 \in
            {<<
              orbitRepaired_orbitProtocol_p_2450, orbitRepaired_orbitProtocol_q_2450
            >>}
              \union __quint_var55 |->
            IF __quint_var56
              = <<
                orbitRepaired_orbitProtocol_p_2450, orbitRepaired_orbitProtocol_q_2450
              >>
            THEN [state |-> "none", offerEpoch |-> 0, pendingOfferEpoch |-> 0]
            ELSE (__quint_var54)[__quint_var56]
        ]
      IN
      LET (*
        @type: (() => Set(<<Str, Str>>));
      *)
      __quint_var58 == DOMAIN __quint_var57
      IN
      [
        __quint_var59 \in
          {<<
            orbitRepaired_orbitProtocol_q_2450, orbitRepaired_orbitProtocol_p_2450
          >>}
            \union __quint_var58 |->
          IF __quint_var59
            = <<
              orbitRepaired_orbitProtocol_q_2450, orbitRepaired_orbitProtocol_p_2450
            >>
          THEN [state |-> "none", offerEpoch |-> 0, pendingOfferEpoch |-> 0]
          ELSE (__quint_var57)[__quint_var59]
      ])
    ELSE orbitRepaired_orbitProtocol_media'
      := (LET (*
        @type: (() => (<<Str, Str>> -> { offerEpoch: Int, pendingOfferEpoch: Int, state: Str }));
      *)
      __quint_var60 == orbitRepaired_orbitProtocol_media
      IN
      LET (*
        @type: (() => Set(<<Str, Str>>));
      *)
      __quint_var61 == DOMAIN __quint_var60
      IN
      [
        __quint_var62 \in
          {<<
            orbitRepaired_orbitProtocol_p_2450, orbitRepaired_orbitProtocol_q_2450
          >>}
            \union __quint_var61 |->
          IF __quint_var62
            = <<
              orbitRepaired_orbitProtocol_p_2450, orbitRepaired_orbitProtocol_q_2450
            >>
          THEN [state |-> "error_closed",
            offerEpoch |-> 0,
            pendingOfferEpoch |-> 0]
          ELSE (__quint_var60)[__quint_var62]
      ]))
    /\ orbitRepaired_orbitProtocol_nextSock'
      := orbitRepaired_orbitProtocol_nextSock
    /\ orbitRepaired_orbitProtocol_nextEventId'
      := orbitRepaired_orbitProtocol_nextEventId
    /\ orbitRepaired_orbitProtocol_sessions'
      := orbitRepaired_orbitProtocol_sessions
    /\ orbitRepaired_orbitProtocol_peersById'
      := orbitRepaired_orbitProtocol_peersById
    /\ orbitRepaired_orbitProtocol_roomMessages'
      := orbitRepaired_orbitProtocol_roomMessages
    /\ orbitRepaired_orbitProtocol_hibernatedCount'
      := orbitRepaired_orbitProtocol_hibernatedCount
    /\ orbitRepaired_orbitProtocol_clients'
      := orbitRepaired_orbitProtocol_clients
    /\ orbitRepaired_orbitProtocol_wireOffers'
      := orbitRepaired_orbitProtocol_wireOffers
    /\ orbitRepaired_orbitProtocol_nearbyDeliveries'
      := orbitRepaired_orbitProtocol_nearbyDeliveries
    /\ orbitRepaired_orbitProtocol_signalRelays'
      := orbitRepaired_orbitProtocol_signalRelays
    /\ orbitRepaired_orbitProtocol_pushEvents'
      := orbitRepaired_orbitProtocol_pushEvents
    /\ orbitRepaired_orbitProtocol_staleOfferApplied'
      := orbitRepaired_orbitProtocol_staleOfferApplied
    /\ orbitRepaired_orbitProtocol_act'
      := [kind |-> "mediaApplyError",
        actor |-> orbitRepaired_orbitProtocol_p_2450,
        target |-> orbitRepaired_orbitProtocol_q_2450,
        detail |-> "closePeer"]

(*
  @type: (() => Bool);
*)
orbitRepaired_orbitProtocol_allSafety ==
  (((((orbitRepaired_orbitProtocol_roomSessionBijection
              /\ orbitRepaired_orbitProtocol_noNearbyChatAcousticLeak)
            /\ orbitRepaired_orbitProtocol_noCrossZoneWebRtcSignal)
          /\ orbitRepaired_orbitProtocol_noSpuriousReconnectPush)
        /\ orbitRepaired_orbitProtocol_noDoubleDesktopNotification)
      /\ orbitRepaired_orbitProtocol_noStaleOfferReplay)
    /\ orbitRepaired_orbitProtocol_noPermanentMediaWedge

(*
  @type: (() => Bool);
*)
orbitRepaired_orbitProtocol_step ==
  \E orbitRepaired_orbitProtocol_p \in orbitRepaired_orbitProtocol_PEERS:
    \E orbitRepaired_orbitProtocol_q \in orbitRepaired_orbitProtocol_PEERS:
      \E orbitRepaired_orbitProtocol_z \in orbitRepaired_orbitProtocol_ZONES:
        orbitRepaired_orbitProtocol_connectAndHello(orbitRepaired_orbitProtocol_p)
          \/ orbitRepaired_orbitProtocol_clientSocketDrop(orbitRepaired_orbitProtocol_p)
          \/ (Cardinality((DOMAIN orbitRepaired_orbitProtocol_sessions)) > 0
            /\ (\E orbitRepaired_orbitProtocol_s \in DOMAIN orbitRepaired_orbitProtocol_sessions:
              orbitRepaired_orbitProtocol_serverDropSocket(orbitRepaired_orbitProtocol_s)))
          \/ orbitRepaired_orbitProtocol_doHibernate
          \/ orbitRepaired_orbitProtocol_moveLocal(orbitRepaired_orbitProtocol_p,
          orbitRepaired_orbitProtocol_z)
          \/ orbitRepaired_orbitProtocol_flushAvatarUpdate(orbitRepaired_orbitProtocol_p)
          \/ orbitRepaired_orbitProtocol_finishRtcConfig(orbitRepaired_orbitProtocol_p)
          \/ orbitRepaired_orbitProtocol_toggleBackground(orbitRepaired_orbitProtocol_p)
          \/ orbitRepaired_orbitProtocol_sendNearbyChat(orbitRepaired_orbitProtocol_p)
          \/ orbitRepaired_orbitProtocol_sendRoomChat(orbitRepaired_orbitProtocol_p)
          \/ orbitRepaired_orbitProtocol_initiatorSendOffer(orbitRepaired_orbitProtocol_p,
          orbitRepaired_orbitProtocol_q)
          \/ (Cardinality(orbitRepaired_orbitProtocol_wireOffers) > 0
            /\ (\E orbitRepaired_orbitProtocol_o \in orbitRepaired_orbitProtocol_wireOffers:
              orbitRepaired_orbitProtocol_politeReceiveOffer(orbitRepaired_orbitProtocol_o[
                "toPeer"
              ], orbitRepaired_orbitProtocol_o["fromPeer"], orbitRepaired_orbitProtocol_o[
                "epoch"
              ])))
          \/ orbitRepaired_orbitProtocol_politeDrainPendingOffer(orbitRepaired_orbitProtocol_p,
          orbitRepaired_orbitProtocol_q)
          \/ orbitRepaired_orbitProtocol_mediaApplyError(orbitRepaired_orbitProtocol_p,
          orbitRepaired_orbitProtocol_q)

(*
  @type: (() => Bool);
*)
q_inv ==
  (orbitRepaired_orbitProtocol_allSafety
      /\ orbitRepaired_orbitProtocol_allSafety)

(*
  @type: (() => Bool);
*)
q_step == orbitRepaired_orbitProtocol_step

================================================================================
