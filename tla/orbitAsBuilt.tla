----------------------------- MODULE orbitAsBuilt -----------------------------

EXTENDS Integers, Sequences, FiniteSets, TLC, Apalache, Variants

VARIABLE
  (*
    @type: Int;
  *)
  orbitAsBuilt_orbitProtocol_nextSock

VARIABLE
  (*
    @type: Int;
  *)
  orbitAsBuilt_orbitProtocol_nextEventId

VARIABLE
  (*
    @type: (Int -> { epoch: Int, owner: Str, zone: Str });
  *)
  orbitAsBuilt_orbitProtocol_sessions

VARIABLE
  (*
    @type: (Str -> Int);
  *)
  orbitAsBuilt_orbitProtocol_peersById

(*
  @type: (() => Set(Str));
*)
orbitAsBuilt_orbitProtocol_PEERS == { "alice", "bob" }

VARIABLE
  (*
    @type: Int;
  *)
  orbitAsBuilt_orbitProtocol_roomMessages

VARIABLE
  (*
    @type: Int;
  *)
  orbitAsBuilt_orbitProtocol_hibernatedCount

VARIABLE
  (*
    @type: (Str -> { avatarDirty: Bool, backgrounded: Bool, connEpoch: Int, knownPeers: Set(Str), localZone: Str, pushSubscribed: Bool, rtcReady: Bool, sock: Int, wsStatus: Str });
  *)
  orbitAsBuilt_orbitProtocol_clients

(*
  @type: (() => { avatarDirty: Bool, backgrounded: Bool, connEpoch: Int, knownPeers: Set(Str), localZone: Str, pushSubscribed: Bool, rtcReady: Bool, sock: Int, wsStatus: Str });
*)
orbitAsBuilt_orbitProtocol_initClient ==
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
  orbitAsBuilt_orbitProtocol_media

(*
  @type: (() => { offerEpoch: Int, pendingOfferEpoch: Int, state: Str });
*)
orbitAsBuilt_orbitProtocol_initMedia ==
  [state |-> "none", offerEpoch |-> 0, pendingOfferEpoch |-> 0]

VARIABLE
  (*
    @type: Set({ epoch: Int, fromPeer: Str, toPeer: Str });
  *)
  orbitAsBuilt_orbitProtocol_wireOffers

VARIABLE
  (*
    @type: Set({ eventId: Int, receiver: Str, receiverLocalZoneAtRecv: Str, sender: Str, senderLocalZoneAtSend: Str });
  *)
  orbitAsBuilt_orbitProtocol_nearbyDeliveries

VARIABLE
  (*
    @type: Set({ fromPeer: Str, fromServerZone: Str, toPeer: Str, toServerZone: Str });
  *)
  orbitAsBuilt_orbitProtocol_signalRelays

VARIABLE
  (*
    @type: Set({ eventId: Int, kind: Str, source: Str, tag: Str, target: Str, wasReconnect: Bool });
  *)
  orbitAsBuilt_orbitProtocol_pushEvents

VARIABLE
  (*
    @type: Bool;
  *)
  orbitAsBuilt_orbitProtocol_staleOfferApplied

VARIABLE
  (*
    @type: { actor: Str, detail: Str, kind: Str, target: Str };
  *)
  orbitAsBuilt_orbitProtocol_act

(*
  @type: (() => Set(Str));
*)
orbitAsBuilt_orbitProtocol_ZONES == { "lounge", "pod0", "meeting" }

(*
  @type: (() => Set(Str));
*)
orbitAsBuilt_orbitProtocol_FIXES == {}

(*
  @type: ((Str, Str) => Bool);
*)
orbitAsBuilt_orbitProtocol_canHear(orbitAsBuilt_orbitProtocol_z1_33, orbitAsBuilt_orbitProtocol_z2_33) ==
  orbitAsBuilt_orbitProtocol_z1_33 = orbitAsBuilt_orbitProtocol_z2_33

(*
  @type: ((Str, Str) => Bool);
*)
orbitAsBuilt_orbitProtocol_isInitiator(orbitAsBuilt_orbitProtocol_a_55, orbitAsBuilt_orbitProtocol_b_55) ==
  (orbitAsBuilt_orbitProtocol_a_55 = "alice"
      /\ orbitAsBuilt_orbitProtocol_b_55 /= "alice")
    \/ (orbitAsBuilt_orbitProtocol_a_55 = "bob"
      /\ orbitAsBuilt_orbitProtocol_b_55 = "carol")

(*
  @type: (() => Set(<<Str, Str>>));
*)
orbitAsBuilt_orbitProtocol_allPairs ==
  {
    orbitAsBuilt_orbitProtocol_pair_204 \in
      orbitAsBuilt_orbitProtocol_PEERS \X orbitAsBuilt_orbitProtocol_PEERS:
      orbitAsBuilt_orbitProtocol_pair_204[1]
        /= orbitAsBuilt_orbitProtocol_pair_204[2]
  }

(*
  @type: ((Str) => Bool);
*)
orbitAsBuilt_orbitProtocol_hasFix(orbitAsBuilt_orbitProtocol_name_63) ==
  orbitAsBuilt_orbitProtocol_name_63 \in orbitAsBuilt_orbitProtocol_FIXES

(*
  @type: (() => Bool);
*)
orbitAsBuilt_orbitProtocol_doHibernate ==
  orbitAsBuilt_orbitProtocol_hibernatedCount < 2
    /\ orbitAsBuilt_orbitProtocol_hibernatedCount'
      := orbitAsBuilt_orbitProtocol_hibernatedCount + 1
    /\ orbitAsBuilt_orbitProtocol_roomMessages' := 0
    /\ orbitAsBuilt_orbitProtocol_peersById'
      := [
        orbitAsBuilt_orbitProtocol_p_1004 \in orbitAsBuilt_orbitProtocol_PEERS |->
          LET (*
            @type: (() => Set(Int));
          *)
          orbitAsBuilt_orbitProtocol_owned ==
            {
              orbitAsBuilt_orbitProtocol_s_982 \in
                DOMAIN orbitAsBuilt_orbitProtocol_sessions:
                orbitAsBuilt_orbitProtocol_sessions[
                  orbitAsBuilt_orbitProtocol_s_982
                ][
                  "owner"
                ]
                  = orbitAsBuilt_orbitProtocol_p_1004
            }
          IN
          IF Cardinality((orbitAsBuilt_orbitProtocol_owned)) > 0
          THEN (LET (*
            @type: ((Int, Int) => Int);
          *)
          __QUINT_LAMBDA0(orbitAsBuilt_orbitProtocol_acc_999, orbitAsBuilt_orbitProtocol_s_999) ==
            IF orbitAsBuilt_orbitProtocol_s_999
              > orbitAsBuilt_orbitProtocol_acc_999
            THEN orbitAsBuilt_orbitProtocol_s_999
            ELSE orbitAsBuilt_orbitProtocol_acc_999
          IN
          ApaFoldSet(__QUINT_LAMBDA0, 0, (orbitAsBuilt_orbitProtocol_owned)))
          ELSE 0
      ]
    /\ orbitAsBuilt_orbitProtocol_nextSock'
      := orbitAsBuilt_orbitProtocol_nextSock
    /\ orbitAsBuilt_orbitProtocol_nextEventId'
      := orbitAsBuilt_orbitProtocol_nextEventId
    /\ orbitAsBuilt_orbitProtocol_sessions'
      := orbitAsBuilt_orbitProtocol_sessions
    /\ orbitAsBuilt_orbitProtocol_clients' := orbitAsBuilt_orbitProtocol_clients
    /\ orbitAsBuilt_orbitProtocol_media' := orbitAsBuilt_orbitProtocol_media
    /\ orbitAsBuilt_orbitProtocol_wireOffers'
      := orbitAsBuilt_orbitProtocol_wireOffers
    /\ orbitAsBuilt_orbitProtocol_nearbyDeliveries'
      := orbitAsBuilt_orbitProtocol_nearbyDeliveries
    /\ orbitAsBuilt_orbitProtocol_signalRelays'
      := orbitAsBuilt_orbitProtocol_signalRelays
    /\ orbitAsBuilt_orbitProtocol_pushEvents'
      := orbitAsBuilt_orbitProtocol_pushEvents
    /\ orbitAsBuilt_orbitProtocol_staleOfferApplied'
      := orbitAsBuilt_orbitProtocol_staleOfferApplied
    /\ orbitAsBuilt_orbitProtocol_act'
      := [kind |-> "doHibernate",
        actor |-> "OfficeRoom",
        target |-> "",
        detail |-> "rehydrate"]

(*
  @type: ((Str) => Bool);
*)
orbitAsBuilt_orbitProtocol_serverHasPeer(orbitAsBuilt_orbitProtocol_p_215) ==
  orbitAsBuilt_orbitProtocol_peersById[orbitAsBuilt_orbitProtocol_p_215] /= 0

(*
  @type: ((Str) => Bool);
*)
orbitAsBuilt_orbitProtocol_flushAvatarUpdate(orbitAsBuilt_orbitProtocol_p_1258) ==
  LET (*
    @type: (() => { avatarDirty: Bool, backgrounded: Bool, connEpoch: Int, knownPeers: Set(Str), localZone: Str, pushSubscribed: Bool, rtcReady: Bool, sock: Int, wsStatus: Str });
  *)
  orbitAsBuilt_orbitProtocol_c ==
    orbitAsBuilt_orbitProtocol_clients[orbitAsBuilt_orbitProtocol_p_1258]
  IN
  (orbitAsBuilt_orbitProtocol_c)["wsStatus"] = "live"
    /\ (orbitAsBuilt_orbitProtocol_c)["avatarDirty"]
    /\ (orbitAsBuilt_orbitProtocol_c)["sock"]
      \in DOMAIN orbitAsBuilt_orbitProtocol_sessions
    /\ (LET (*
      @type: (() => { epoch: Int, owner: Str, zone: Str });
    *)
    orbitAsBuilt_orbitProtocol_s ==
      orbitAsBuilt_orbitProtocol_sessions[
        (orbitAsBuilt_orbitProtocol_c)["sock"]
      ]
    IN
    orbitAsBuilt_orbitProtocol_sessions'
        := (LET (*
          @type: (() => (Int -> { epoch: Int, owner: Str, zone: Str }));
        *)
        __quint_var15 == orbitAsBuilt_orbitProtocol_sessions
        IN
        LET (*
          @type: (() => Set(Int));
        *)
        __quint_var16 == DOMAIN __quint_var15
        IN
        [
          __quint_var17 \in
            {(orbitAsBuilt_orbitProtocol_c)["sock"]} \union __quint_var16 |->
            IF __quint_var17 = (orbitAsBuilt_orbitProtocol_c)["sock"]
            THEN [
              (orbitAsBuilt_orbitProtocol_s) EXCEPT
                !["zone"] = (orbitAsBuilt_orbitProtocol_c)["localZone"]
            ]
            ELSE (__quint_var15)[__quint_var17]
        ])
      /\ orbitAsBuilt_orbitProtocol_clients'
        := (LET (*
          @type: (() => (Str -> { avatarDirty: Bool, backgrounded: Bool, connEpoch: Int, knownPeers: Set(Str), localZone: Str, pushSubscribed: Bool, rtcReady: Bool, sock: Int, wsStatus: Str }));
        *)
        __quint_var18 == orbitAsBuilt_orbitProtocol_clients
        IN
        LET (*
          @type: (() => Set(Str));
        *)
        __quint_var19 == DOMAIN __quint_var18
        IN
        [
          __quint_var20 \in
            {orbitAsBuilt_orbitProtocol_p_1258} \union __quint_var19 |->
            IF __quint_var20 = orbitAsBuilt_orbitProtocol_p_1258
            THEN [
              (orbitAsBuilt_orbitProtocol_c) EXCEPT
                !["avatarDirty"] = FALSE
            ]
            ELSE (__quint_var18)[__quint_var20]
        ])
      /\ orbitAsBuilt_orbitProtocol_nextSock'
        := orbitAsBuilt_orbitProtocol_nextSock
      /\ orbitAsBuilt_orbitProtocol_nextEventId'
        := orbitAsBuilt_orbitProtocol_nextEventId
      /\ orbitAsBuilt_orbitProtocol_peersById'
        := orbitAsBuilt_orbitProtocol_peersById
      /\ orbitAsBuilt_orbitProtocol_roomMessages'
        := orbitAsBuilt_orbitProtocol_roomMessages
      /\ orbitAsBuilt_orbitProtocol_hibernatedCount'
        := orbitAsBuilt_orbitProtocol_hibernatedCount
      /\ orbitAsBuilt_orbitProtocol_media' := orbitAsBuilt_orbitProtocol_media
      /\ orbitAsBuilt_orbitProtocol_wireOffers'
        := orbitAsBuilt_orbitProtocol_wireOffers
      /\ orbitAsBuilt_orbitProtocol_nearbyDeliveries'
        := orbitAsBuilt_orbitProtocol_nearbyDeliveries
      /\ orbitAsBuilt_orbitProtocol_signalRelays'
        := orbitAsBuilt_orbitProtocol_signalRelays
      /\ orbitAsBuilt_orbitProtocol_pushEvents'
        := orbitAsBuilt_orbitProtocol_pushEvents
      /\ orbitAsBuilt_orbitProtocol_staleOfferApplied'
        := orbitAsBuilt_orbitProtocol_staleOfferApplied
      /\ orbitAsBuilt_orbitProtocol_act'
        := [kind |-> "flushAvatarUpdate",
          actor |-> orbitAsBuilt_orbitProtocol_p_1258,
          target |-> "",
          detail |-> (orbitAsBuilt_orbitProtocol_c)["localZone"]])

(*
  @type: ((Str) => Bool);
*)
orbitAsBuilt_orbitProtocol_finishRtcConfig(orbitAsBuilt_orbitProtocol_p_1329) ==
  LET (*
    @type: (() => { avatarDirty: Bool, backgrounded: Bool, connEpoch: Int, knownPeers: Set(Str), localZone: Str, pushSubscribed: Bool, rtcReady: Bool, sock: Int, wsStatus: Str });
  *)
  orbitAsBuilt_orbitProtocol_c ==
    orbitAsBuilt_orbitProtocol_clients[orbitAsBuilt_orbitProtocol_p_1329]
  IN
  ~((orbitAsBuilt_orbitProtocol_c)["rtcReady"])
    /\ orbitAsBuilt_orbitProtocol_clients'
      := (LET (*
        @type: (() => (Str -> { avatarDirty: Bool, backgrounded: Bool, connEpoch: Int, knownPeers: Set(Str), localZone: Str, pushSubscribed: Bool, rtcReady: Bool, sock: Int, wsStatus: Str }));
      *)
      __quint_var21 == orbitAsBuilt_orbitProtocol_clients
      IN
      LET (*@type: (() => Set(Str)); *) __quint_var22 == DOMAIN __quint_var21 IN
      [
        __quint_var23 \in
          {orbitAsBuilt_orbitProtocol_p_1329} \union __quint_var22 |->
          IF __quint_var23 = orbitAsBuilt_orbitProtocol_p_1329
          THEN [ (orbitAsBuilt_orbitProtocol_c) EXCEPT !["rtcReady"] = TRUE ]
          ELSE (__quint_var21)[__quint_var23]
      ])
    /\ orbitAsBuilt_orbitProtocol_nextSock'
      := orbitAsBuilt_orbitProtocol_nextSock
    /\ orbitAsBuilt_orbitProtocol_nextEventId'
      := orbitAsBuilt_orbitProtocol_nextEventId
    /\ orbitAsBuilt_orbitProtocol_sessions'
      := orbitAsBuilt_orbitProtocol_sessions
    /\ orbitAsBuilt_orbitProtocol_peersById'
      := orbitAsBuilt_orbitProtocol_peersById
    /\ orbitAsBuilt_orbitProtocol_roomMessages'
      := orbitAsBuilt_orbitProtocol_roomMessages
    /\ orbitAsBuilt_orbitProtocol_hibernatedCount'
      := orbitAsBuilt_orbitProtocol_hibernatedCount
    /\ orbitAsBuilt_orbitProtocol_media' := orbitAsBuilt_orbitProtocol_media
    /\ orbitAsBuilt_orbitProtocol_wireOffers'
      := orbitAsBuilt_orbitProtocol_wireOffers
    /\ orbitAsBuilt_orbitProtocol_nearbyDeliveries'
      := orbitAsBuilt_orbitProtocol_nearbyDeliveries
    /\ orbitAsBuilt_orbitProtocol_signalRelays'
      := orbitAsBuilt_orbitProtocol_signalRelays
    /\ orbitAsBuilt_orbitProtocol_pushEvents'
      := orbitAsBuilt_orbitProtocol_pushEvents
    /\ orbitAsBuilt_orbitProtocol_staleOfferApplied'
      := orbitAsBuilt_orbitProtocol_staleOfferApplied
    /\ orbitAsBuilt_orbitProtocol_act'
      := [kind |-> "finishRtcConfig",
        actor |-> orbitAsBuilt_orbitProtocol_p_1329,
        target |-> "",
        detail |-> "ready"]

(*
  @type: ((Str) => Bool);
*)
orbitAsBuilt_orbitProtocol_toggleBackground(orbitAsBuilt_orbitProtocol_p_1404) ==
  LET (*
    @type: (() => { avatarDirty: Bool, backgrounded: Bool, connEpoch: Int, knownPeers: Set(Str), localZone: Str, pushSubscribed: Bool, rtcReady: Bool, sock: Int, wsStatus: Str });
  *)
  orbitAsBuilt_orbitProtocol_c ==
    orbitAsBuilt_orbitProtocol_clients[orbitAsBuilt_orbitProtocol_p_1404]
  IN
  orbitAsBuilt_orbitProtocol_clients'
      := (LET (*
        @type: (() => (Str -> { avatarDirty: Bool, backgrounded: Bool, connEpoch: Int, knownPeers: Set(Str), localZone: Str, pushSubscribed: Bool, rtcReady: Bool, sock: Int, wsStatus: Str }));
      *)
      __quint_var24 == orbitAsBuilt_orbitProtocol_clients
      IN
      LET (*@type: (() => Set(Str)); *) __quint_var25 == DOMAIN __quint_var24 IN
      [
        __quint_var26 \in
          {orbitAsBuilt_orbitProtocol_p_1404} \union __quint_var25 |->
          IF __quint_var26 = orbitAsBuilt_orbitProtocol_p_1404
          THEN [
            (orbitAsBuilt_orbitProtocol_c) EXCEPT
              !["backgrounded"] =
                ~((orbitAsBuilt_orbitProtocol_c)["backgrounded"])
          ]
          ELSE (__quint_var24)[__quint_var26]
      ])
    /\ orbitAsBuilt_orbitProtocol_nextSock'
      := orbitAsBuilt_orbitProtocol_nextSock
    /\ orbitAsBuilt_orbitProtocol_nextEventId'
      := orbitAsBuilt_orbitProtocol_nextEventId
    /\ orbitAsBuilt_orbitProtocol_sessions'
      := orbitAsBuilt_orbitProtocol_sessions
    /\ orbitAsBuilt_orbitProtocol_peersById'
      := orbitAsBuilt_orbitProtocol_peersById
    /\ orbitAsBuilt_orbitProtocol_roomMessages'
      := orbitAsBuilt_orbitProtocol_roomMessages
    /\ orbitAsBuilt_orbitProtocol_hibernatedCount'
      := orbitAsBuilt_orbitProtocol_hibernatedCount
    /\ orbitAsBuilt_orbitProtocol_media' := orbitAsBuilt_orbitProtocol_media
    /\ orbitAsBuilt_orbitProtocol_wireOffers'
      := orbitAsBuilt_orbitProtocol_wireOffers
    /\ orbitAsBuilt_orbitProtocol_nearbyDeliveries'
      := orbitAsBuilt_orbitProtocol_nearbyDeliveries
    /\ orbitAsBuilt_orbitProtocol_signalRelays'
      := orbitAsBuilt_orbitProtocol_signalRelays
    /\ orbitAsBuilt_orbitProtocol_pushEvents'
      := orbitAsBuilt_orbitProtocol_pushEvents
    /\ orbitAsBuilt_orbitProtocol_staleOfferApplied'
      := orbitAsBuilt_orbitProtocol_staleOfferApplied
    /\ orbitAsBuilt_orbitProtocol_act'
      := [kind |-> "toggleBackground",
        actor |-> orbitAsBuilt_orbitProtocol_p_1404,
        target |-> "",
        detail |->
          IF (orbitAsBuilt_orbitProtocol_c)["backgrounded"]
          THEN "foreground"
          ELSE "background"]

(*
  @type: (() => Bool);
*)
orbitAsBuilt_orbitProtocol_roomSessionBijection ==
  (\A orbitAsBuilt_orbitProtocol_s_2545 \in DOMAIN orbitAsBuilt_orbitProtocol_sessions:
      LET (*
        @type: (() => Str);
      *)
      orbitAsBuilt_orbitProtocol_owner ==
        orbitAsBuilt_orbitProtocol_sessions[orbitAsBuilt_orbitProtocol_s_2545][
          "owner"
        ]
      IN
      orbitAsBuilt_orbitProtocol_owner = ""
        \/ orbitAsBuilt_orbitProtocol_peersById[
          (orbitAsBuilt_orbitProtocol_owner)
        ]
          = orbitAsBuilt_orbitProtocol_s_2545)
    /\ (\A orbitAsBuilt_orbitProtocol_p_2570 \in orbitAsBuilt_orbitProtocol_PEERS:
      LET (*
        @type: (() => Int);
      *)
      orbitAsBuilt_orbitProtocol_s ==
        orbitAsBuilt_orbitProtocol_peersById[orbitAsBuilt_orbitProtocol_p_2570]
      IN
      orbitAsBuilt_orbitProtocol_s = 0
        \/ (orbitAsBuilt_orbitProtocol_s
            \in DOMAIN orbitAsBuilt_orbitProtocol_sessions
          /\ orbitAsBuilt_orbitProtocol_sessions[(orbitAsBuilt_orbitProtocol_s)][
            "owner"
          ]
            = orbitAsBuilt_orbitProtocol_p_2570))

(*
  @type: (() => Bool);
*)
orbitAsBuilt_orbitProtocol_noNearbyChatAcousticLeak ==
  \A orbitAsBuilt_orbitProtocol_d_2584 \in orbitAsBuilt_orbitProtocol_nearbyDeliveries:
    orbitAsBuilt_orbitProtocol_canHear(orbitAsBuilt_orbitProtocol_d_2584[
      "senderLocalZoneAtSend"
    ], orbitAsBuilt_orbitProtocol_d_2584["receiverLocalZoneAtRecv"])

(*
  @type: (() => Bool);
*)
orbitAsBuilt_orbitProtocol_noCrossZoneWebRtcSignal ==
  \A orbitAsBuilt_orbitProtocol_r_2597 \in orbitAsBuilt_orbitProtocol_signalRelays:
    orbitAsBuilt_orbitProtocol_canHear(orbitAsBuilt_orbitProtocol_r_2597[
      "fromServerZone"
    ], orbitAsBuilt_orbitProtocol_r_2597["toServerZone"])

(*
  @type: (() => Bool);
*)
orbitAsBuilt_orbitProtocol_noSpuriousReconnectPush ==
  \A orbitAsBuilt_orbitProtocol_e_2607 \in orbitAsBuilt_orbitProtocol_pushEvents:
    ~(orbitAsBuilt_orbitProtocol_e_2607["wasReconnect"])

(*
  @type: (() => Bool);
*)
orbitAsBuilt_orbitProtocol_noDoubleDesktopNotification ==
  \A orbitAsBuilt_orbitProtocol_e1_2648 \in orbitAsBuilt_orbitProtocol_pushEvents:
    \A orbitAsBuilt_orbitProtocol_e2_2646 \in orbitAsBuilt_orbitProtocol_pushEvents:
      (orbitAsBuilt_orbitProtocol_e1_2648["eventId"]
            = orbitAsBuilt_orbitProtocol_e2_2646["eventId"]
          /\ orbitAsBuilt_orbitProtocol_e1_2648["target"]
            = orbitAsBuilt_orbitProtocol_e2_2646["target"])
        /\ orbitAsBuilt_orbitProtocol_e1_2648["source"]
          /= orbitAsBuilt_orbitProtocol_e2_2646["source"]
        => orbitAsBuilt_orbitProtocol_e1_2648["tag"]
          = orbitAsBuilt_orbitProtocol_e2_2646["tag"]

(*
  @type: (() => Bool);
*)
orbitAsBuilt_orbitProtocol_noStaleOfferReplay ==
  ~orbitAsBuilt_orbitProtocol_staleOfferApplied

(*
  @type: (() => Bool);
*)
orbitAsBuilt_orbitProtocol_init ==
  orbitAsBuilt_orbitProtocol_nextSock = 1
    /\ orbitAsBuilt_orbitProtocol_nextEventId = 1
    /\ orbitAsBuilt_orbitProtocol_sessions = SetAsFun({})
    /\ orbitAsBuilt_orbitProtocol_peersById
      = [
        orbitAsBuilt_orbitProtocol___245 \in orbitAsBuilt_orbitProtocol_PEERS |->
          0
      ]
    /\ orbitAsBuilt_orbitProtocol_roomMessages = 0
    /\ orbitAsBuilt_orbitProtocol_hibernatedCount = 0
    /\ orbitAsBuilt_orbitProtocol_clients
      = [
        orbitAsBuilt_orbitProtocol___258 \in orbitAsBuilt_orbitProtocol_PEERS |->
          orbitAsBuilt_orbitProtocol_initClient
      ]
    /\ orbitAsBuilt_orbitProtocol_media
      = [
        orbitAsBuilt_orbitProtocol___265 \in orbitAsBuilt_orbitProtocol_allPairs |->
          orbitAsBuilt_orbitProtocol_initMedia
      ]
    /\ orbitAsBuilt_orbitProtocol_wireOffers = {}
    /\ orbitAsBuilt_orbitProtocol_nearbyDeliveries = {}
    /\ orbitAsBuilt_orbitProtocol_signalRelays = {}
    /\ orbitAsBuilt_orbitProtocol_pushEvents = {}
    /\ orbitAsBuilt_orbitProtocol_staleOfferApplied = FALSE
    /\ orbitAsBuilt_orbitProtocol_act
      = [kind |-> "init", actor |-> "", target |-> "", detail |-> ""]

(*
  @type: ((Str) => Bool);
*)
orbitAsBuilt_orbitProtocol_connectAndHello(orbitAsBuilt_orbitProtocol_p_649) ==
  LET (*
    @type: (() => { avatarDirty: Bool, backgrounded: Bool, connEpoch: Int, knownPeers: Set(Str), localZone: Str, pushSubscribed: Bool, rtcReady: Bool, sock: Int, wsStatus: Str });
  *)
  orbitAsBuilt_orbitProtocol_c ==
    orbitAsBuilt_orbitProtocol_clients[orbitAsBuilt_orbitProtocol_p_649]
  IN
  LET (*
    @type: (() => Int);
  *)
  orbitAsBuilt_orbitProtocol_sNew == orbitAsBuilt_orbitProtocol_nextSock
  IN
  LET (*
    @type: (() => Int);
  *)
  orbitAsBuilt_orbitProtocol_newEpoch ==
    (orbitAsBuilt_orbitProtocol_c)["connEpoch"] + 1
  IN
  LET (*
    @type: (() => Int);
  *)
  orbitAsBuilt_orbitProtocol_oldSock ==
    orbitAsBuilt_orbitProtocol_peersById[orbitAsBuilt_orbitProtocol_p_649]
  IN
  LET (*
    @type: (() => Bool);
  *)
  orbitAsBuilt_orbitProtocol_isTakeover ==
    orbitAsBuilt_orbitProtocol_oldSock /= 0
  IN
  LET (*
    @type: (() => Int);
  *)
  orbitAsBuilt_orbitProtocol_eid == orbitAsBuilt_orbitProtocol_nextEventId
  IN
  LET (*
    @type: (() => (Int -> { epoch: Int, owner: Str, zone: Str }));
  *)
  orbitAsBuilt_orbitProtocol_sessionsAfterEvict ==
    IF orbitAsBuilt_orbitProtocol_isTakeover
    THEN [
      orbitAsBuilt_orbitProtocol_k_332 \in
        DOMAIN orbitAsBuilt_orbitProtocol_sessions
          \ {(orbitAsBuilt_orbitProtocol_oldSock)} |->
        orbitAsBuilt_orbitProtocol_sessions[orbitAsBuilt_orbitProtocol_k_332]
    ]
    ELSE orbitAsBuilt_orbitProtocol_sessions
  IN
  LET (*
    @type: (() => (Int -> { epoch: Int, owner: Str, zone: Str }));
  *)
  orbitAsBuilt_orbitProtocol_nextSessions ==
    LET (*
      @type: (() => (Int -> { epoch: Int, owner: Str, zone: Str }));
    *)
    __quint_var0 == orbitAsBuilt_orbitProtocol_sessionsAfterEvict
    IN
    LET (*@type: (() => Set(Int)); *) __quint_var1 == DOMAIN __quint_var0 IN
    [
      __quint_var2 \in {(orbitAsBuilt_orbitProtocol_sNew)} \union __quint_var1 |->
        IF __quint_var2 = orbitAsBuilt_orbitProtocol_sNew
        THEN [owner |-> orbitAsBuilt_orbitProtocol_p_649,
          zone |-> (orbitAsBuilt_orbitProtocol_c)["localZone"],
          epoch |-> orbitAsBuilt_orbitProtocol_newEpoch]
        ELSE (__quint_var0)[__quint_var2]
    ]
  IN
  LET (*
    @type: (() => (Str -> Int));
  *)
  orbitAsBuilt_orbitProtocol_nextPeersById ==
    LET (*
      @type: (() => (Str -> Int));
    *)
    __quint_var3 == orbitAsBuilt_orbitProtocol_peersById
    IN
    LET (*@type: (() => Set(Str)); *) __quint_var4 == DOMAIN __quint_var3 IN
    [
      __quint_var5 \in {orbitAsBuilt_orbitProtocol_p_649} \union __quint_var4 |->
        IF __quint_var5 = orbitAsBuilt_orbitProtocol_p_649
        THEN orbitAsBuilt_orbitProtocol_sNew
        ELSE (__quint_var3)[__quint_var5]
    ]
  IN
  LET (*
    @type: (() => Set(Str));
  *)
  orbitAsBuilt_orbitProtocol_livePeersOnServer ==
    {
      orbitAsBuilt_orbitProtocol_q_362 \in orbitAsBuilt_orbitProtocol_PEERS:
        (orbitAsBuilt_orbitProtocol_nextPeersById)[
          orbitAsBuilt_orbitProtocol_q_362
        ]
          /= 0
    }
  IN
  LET (*
    @type: (() => (Str -> { avatarDirty: Bool, backgrounded: Bool, connEpoch: Int, knownPeers: Set(Str), localZone: Str, pushSubscribed: Bool, rtcReady: Bool, sock: Int, wsStatus: Str }));
  *)
  orbitAsBuilt_orbitProtocol_nextClients ==
    [
      orbitAsBuilt_orbitProtocol_q_411 \in orbitAsBuilt_orbitProtocol_PEERS |->
        IF orbitAsBuilt_orbitProtocol_q_411 = orbitAsBuilt_orbitProtocol_p_649
        THEN [
          [
            [
              [
                [ (orbitAsBuilt_orbitProtocol_c) EXCEPT !["wsStatus"] = "live" ]
                  EXCEPT
                  !["sock"] = orbitAsBuilt_orbitProtocol_sNew
              ] EXCEPT
                !["connEpoch"] = orbitAsBuilt_orbitProtocol_newEpoch
            ] EXCEPT
              !["avatarDirty"] = FALSE
          ] EXCEPT
            !["knownPeers"] =
              orbitAsBuilt_orbitProtocol_livePeersOnServer
                \ {orbitAsBuilt_orbitProtocol_p_649}
        ]
        ELSE LET (*
          @type: (() => { avatarDirty: Bool, backgrounded: Bool, connEpoch: Int, knownPeers: Set(Str), localZone: Str, pushSubscribed: Bool, rtcReady: Bool, sock: Int, wsStatus: Str });
        *)
        orbitAsBuilt_orbitProtocol_cq ==
          orbitAsBuilt_orbitProtocol_clients[orbitAsBuilt_orbitProtocol_q_411]
        IN
        IF (orbitAsBuilt_orbitProtocol_cq)["wsStatus"] = "live"
        THEN [
          (orbitAsBuilt_orbitProtocol_cq) EXCEPT
            !["knownPeers"] =
              (orbitAsBuilt_orbitProtocol_cq)["knownPeers"]
                \union {orbitAsBuilt_orbitProtocol_p_649}
        ]
        ELSE orbitAsBuilt_orbitProtocol_cq
    ]
  IN
  LET (*
    @type: (() => Bool);
  *)
  orbitAsBuilt_orbitProtocol_shouldPushJoin ==
    ~(orbitAsBuilt_orbitProtocol_isTakeover
      /\ orbitAsBuilt_orbitProtocol_hasFix("silentTakeover"))
  IN
  LET (*
    @type: (() => Set({ eventId: Int, kind: Str, source: Str, tag: Str, target: Str, wasReconnect: Bool }));
  *)
  orbitAsBuilt_orbitProtocol_webPushes ==
    IF orbitAsBuilt_orbitProtocol_shouldPushJoin
    THEN {
      ([eventId |-> orbitAsBuilt_orbitProtocol_eid,
        target |-> orbitAsBuilt_orbitProtocol_q_458,
        kind |-> "join",
        source |-> "webpush",
        tag |->
          IF orbitAsBuilt_orbitProtocol_hasFix("dedupDesktopPush")
          THEN "join-shared"
          ELSE "join-server-ts",
        wasReconnect |-> orbitAsBuilt_orbitProtocol_isTakeover]):
        orbitAsBuilt_orbitProtocol_q_458 \in
          {
            orbitAsBuilt_orbitProtocol_q_438 \in
              orbitAsBuilt_orbitProtocol_PEERS:
              (orbitAsBuilt_orbitProtocol_q_438
                    /= orbitAsBuilt_orbitProtocol_p_649
                  /\ orbitAsBuilt_orbitProtocol_clients[
                    orbitAsBuilt_orbitProtocol_q_438
                  ][
                    "pushSubscribed"
                  ])
                /\ orbitAsBuilt_orbitProtocol_clients[
                  orbitAsBuilt_orbitProtocol_q_438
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
  orbitAsBuilt_orbitProtocol_localPushes ==
    IF orbitAsBuilt_orbitProtocol_shouldPushJoin
    THEN {
      ([eventId |-> orbitAsBuilt_orbitProtocol_eid,
        target |-> orbitAsBuilt_orbitProtocol_q_503,
        kind |-> "join",
        source |-> "local",
        tag |->
          IF orbitAsBuilt_orbitProtocol_hasFix("dedupDesktopPush")
          THEN "join-shared"
          ELSE "join-client-ts",
        wasReconnect |-> orbitAsBuilt_orbitProtocol_isTakeover]):
        orbitAsBuilt_orbitProtocol_q_503 \in
          {
            orbitAsBuilt_orbitProtocol_q_483 \in
              orbitAsBuilt_orbitProtocol_PEERS:
              (orbitAsBuilt_orbitProtocol_q_483
                    /= orbitAsBuilt_orbitProtocol_p_649
                  /\ orbitAsBuilt_orbitProtocol_clients[
                    orbitAsBuilt_orbitProtocol_q_483
                  ][
                    "wsStatus"
                  ]
                    = "live")
                /\ orbitAsBuilt_orbitProtocol_clients[
                  orbitAsBuilt_orbitProtocol_q_483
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
  orbitAsBuilt_orbitProtocol_nextMedia ==
    [
      orbitAsBuilt_orbitProtocol_pair_553 \in
        orbitAsBuilt_orbitProtocol_allPairs |->
        LET (*
          @type: (() => { offerEpoch: Int, pendingOfferEpoch: Int, state: Str });
        *)
        orbitAsBuilt_orbitProtocol_m ==
          orbitAsBuilt_orbitProtocol_media[orbitAsBuilt_orbitProtocol_pair_553]
        IN
        IF orbitAsBuilt_orbitProtocol_pair_553[1]
          = orbitAsBuilt_orbitProtocol_p_649
        THEN [state |-> "none",
          offerEpoch |-> 0,
          pendingOfferEpoch |->
            IF orbitAsBuilt_orbitProtocol_hasFix("clearPendingOnLeave")
            THEN 0
            ELSE (orbitAsBuilt_orbitProtocol_m)["pendingOfferEpoch"]]
        ELSE IF (orbitAsBuilt_orbitProtocol_pair_553[2]
              = orbitAsBuilt_orbitProtocol_p_649
            /\ orbitAsBuilt_orbitProtocol_hasFix("recoverMediaWedge"))
          /\ orbitAsBuilt_orbitProtocol_isTakeover
        THEN [state |-> "none", offerEpoch |-> 0, pendingOfferEpoch |-> 0]
        ELSE orbitAsBuilt_orbitProtocol_m
    ]
  IN
  ((orbitAsBuilt_orbitProtocol_c)["wsStatus"] = "offline"
      \/ (orbitAsBuilt_orbitProtocol_c)["wsStatus"] = "live")
    /\ orbitAsBuilt_orbitProtocol_nextSock <= 8
    /\ orbitAsBuilt_orbitProtocol_nextSock'
      := orbitAsBuilt_orbitProtocol_nextSock + 1
    /\ orbitAsBuilt_orbitProtocol_nextEventId'
      := orbitAsBuilt_orbitProtocol_nextEventId + 1
    /\ orbitAsBuilt_orbitProtocol_sessions'
      := orbitAsBuilt_orbitProtocol_nextSessions
    /\ orbitAsBuilt_orbitProtocol_peersById'
      := orbitAsBuilt_orbitProtocol_nextPeersById
    /\ orbitAsBuilt_orbitProtocol_clients'
      := orbitAsBuilt_orbitProtocol_nextClients
    /\ orbitAsBuilt_orbitProtocol_media' := orbitAsBuilt_orbitProtocol_nextMedia
    /\ orbitAsBuilt_orbitProtocol_pushEvents'
      := (orbitAsBuilt_orbitProtocol_pushEvents
        \union orbitAsBuilt_orbitProtocol_webPushes)
        \union orbitAsBuilt_orbitProtocol_localPushes
    /\ orbitAsBuilt_orbitProtocol_roomMessages'
      := orbitAsBuilt_orbitProtocol_roomMessages
    /\ orbitAsBuilt_orbitProtocol_hibernatedCount'
      := orbitAsBuilt_orbitProtocol_hibernatedCount
    /\ orbitAsBuilt_orbitProtocol_wireOffers'
      := orbitAsBuilt_orbitProtocol_wireOffers
    /\ orbitAsBuilt_orbitProtocol_nearbyDeliveries'
      := orbitAsBuilt_orbitProtocol_nearbyDeliveries
    /\ orbitAsBuilt_orbitProtocol_signalRelays'
      := orbitAsBuilt_orbitProtocol_signalRelays
    /\ orbitAsBuilt_orbitProtocol_staleOfferApplied'
      := orbitAsBuilt_orbitProtocol_staleOfferApplied
    /\ orbitAsBuilt_orbitProtocol_act'
      := [kind |->
          IF orbitAsBuilt_orbitProtocol_isTakeover
          THEN "reconnectTakeover"
          ELSE "connectAndHello",
        actor |-> orbitAsBuilt_orbitProtocol_p_649,
        target |-> "",
        detail |-> (orbitAsBuilt_orbitProtocol_c)["localZone"]]

(*
  @type: ((Str) => Bool);
*)
orbitAsBuilt_orbitProtocol_clientSocketDrop(orbitAsBuilt_orbitProtocol_p_746) ==
  LET (*
    @type: (() => { avatarDirty: Bool, backgrounded: Bool, connEpoch: Int, knownPeers: Set(Str), localZone: Str, pushSubscribed: Bool, rtcReady: Bool, sock: Int, wsStatus: Str });
  *)
  orbitAsBuilt_orbitProtocol_c ==
    orbitAsBuilt_orbitProtocol_clients[orbitAsBuilt_orbitProtocol_p_746]
  IN
  (orbitAsBuilt_orbitProtocol_c)["wsStatus"] = "live"
    /\ orbitAsBuilt_orbitProtocol_clients'
      := (LET (*
        @type: (() => (Str -> { avatarDirty: Bool, backgrounded: Bool, connEpoch: Int, knownPeers: Set(Str), localZone: Str, pushSubscribed: Bool, rtcReady: Bool, sock: Int, wsStatus: Str }));
      *)
      __quint_var6 == orbitAsBuilt_orbitProtocol_clients
      IN
      LET (*@type: (() => Set(Str)); *) __quint_var7 == DOMAIN __quint_var6 IN
      [
        __quint_var8 \in {orbitAsBuilt_orbitProtocol_p_746} \union __quint_var7 |->
          IF __quint_var8 = orbitAsBuilt_orbitProtocol_p_746
          THEN [
            [
              [
                (orbitAsBuilt_orbitProtocol_c) EXCEPT
                  !["wsStatus"] = "offline"
              ] EXCEPT
                !["sock"] = 0
            ] EXCEPT
              !["knownPeers"] = {}
          ]
          ELSE (__quint_var6)[__quint_var8]
      ])
    /\ orbitAsBuilt_orbitProtocol_media'
      := [
        orbitAsBuilt_orbitProtocol_pair_696 \in
          orbitAsBuilt_orbitProtocol_allPairs |->
          IF orbitAsBuilt_orbitProtocol_pair_696[1]
            = orbitAsBuilt_orbitProtocol_p_746
          THEN [state |-> "none", offerEpoch |-> 0, pendingOfferEpoch |-> 0]
          ELSE orbitAsBuilt_orbitProtocol_media[
            orbitAsBuilt_orbitProtocol_pair_696
          ]
      ]
    /\ orbitAsBuilt_orbitProtocol_nextSock'
      := orbitAsBuilt_orbitProtocol_nextSock
    /\ orbitAsBuilt_orbitProtocol_nextEventId'
      := orbitAsBuilt_orbitProtocol_nextEventId
    /\ orbitAsBuilt_orbitProtocol_sessions'
      := orbitAsBuilt_orbitProtocol_sessions
    /\ orbitAsBuilt_orbitProtocol_peersById'
      := orbitAsBuilt_orbitProtocol_peersById
    /\ orbitAsBuilt_orbitProtocol_roomMessages'
      := orbitAsBuilt_orbitProtocol_roomMessages
    /\ orbitAsBuilt_orbitProtocol_hibernatedCount'
      := orbitAsBuilt_orbitProtocol_hibernatedCount
    /\ orbitAsBuilt_orbitProtocol_wireOffers'
      := orbitAsBuilt_orbitProtocol_wireOffers
    /\ orbitAsBuilt_orbitProtocol_nearbyDeliveries'
      := orbitAsBuilt_orbitProtocol_nearbyDeliveries
    /\ orbitAsBuilt_orbitProtocol_signalRelays'
      := orbitAsBuilt_orbitProtocol_signalRelays
    /\ orbitAsBuilt_orbitProtocol_pushEvents'
      := orbitAsBuilt_orbitProtocol_pushEvents
    /\ orbitAsBuilt_orbitProtocol_staleOfferApplied'
      := orbitAsBuilt_orbitProtocol_staleOfferApplied
    /\ orbitAsBuilt_orbitProtocol_act'
      := [kind |-> "clientSocketDrop",
        actor |-> orbitAsBuilt_orbitProtocol_p_746,
        target |-> "",
        detail |-> "half-open"]

(*
  @type: ((Int) => Bool);
*)
orbitAsBuilt_orbitProtocol_serverDropSocket(orbitAsBuilt_orbitProtocol_s_956) ==
  orbitAsBuilt_orbitProtocol_s_956
      \in DOMAIN orbitAsBuilt_orbitProtocol_sessions
    /\ (LET (*
      @type: (() => { epoch: Int, owner: Str, zone: Str });
    *)
    orbitAsBuilt_orbitProtocol_sess ==
      orbitAsBuilt_orbitProtocol_sessions[orbitAsBuilt_orbitProtocol_s_956]
    IN
    LET (*
      @type: (() => Str);
    *)
    orbitAsBuilt_orbitProtocol_owner ==
      (orbitAsBuilt_orbitProtocol_sess)["owner"]
    IN
    LET (*
      @type: (() => (Int -> { epoch: Int, owner: Str, zone: Str }));
    *)
    orbitAsBuilt_orbitProtocol_nextSessions ==
      [
        orbitAsBuilt_orbitProtocol_k_772 \in
          DOMAIN orbitAsBuilt_orbitProtocol_sessions
            \ {orbitAsBuilt_orbitProtocol_s_956} |->
          orbitAsBuilt_orbitProtocol_sessions[orbitAsBuilt_orbitProtocol_k_772]
      ]
    IN
    LET (*
      @type: (() => (Str -> Int));
    *)
    orbitAsBuilt_orbitProtocol_nextPeersById ==
      IF orbitAsBuilt_orbitProtocol_owner /= ""
        /\ orbitAsBuilt_orbitProtocol_peersById[
          (orbitAsBuilt_orbitProtocol_owner)
        ]
          = orbitAsBuilt_orbitProtocol_s_956
      THEN LET (*
        @type: (() => (Str -> Int));
      *)
      __quint_var9 == orbitAsBuilt_orbitProtocol_peersById
      IN
      LET (*@type: (() => Set(Str)); *) __quint_var10 == DOMAIN __quint_var9 IN
      [
        __quint_var11 \in
          {(orbitAsBuilt_orbitProtocol_owner)} \union __quint_var10 |->
          IF __quint_var11 = orbitAsBuilt_orbitProtocol_owner
          THEN 0
          ELSE (__quint_var9)[__quint_var11]
      ]
      ELSE orbitAsBuilt_orbitProtocol_peersById
    IN
    orbitAsBuilt_orbitProtocol_sessions'
        := orbitAsBuilt_orbitProtocol_nextSessions
      /\ orbitAsBuilt_orbitProtocol_peersById'
        := orbitAsBuilt_orbitProtocol_nextPeersById
      /\ orbitAsBuilt_orbitProtocol_clients'
        := [
          orbitAsBuilt_orbitProtocol_q_844 \in orbitAsBuilt_orbitProtocol_PEERS |->
            LET (*
              @type: (() => { avatarDirty: Bool, backgrounded: Bool, connEpoch: Int, knownPeers: Set(Str), localZone: Str, pushSubscribed: Bool, rtcReady: Bool, sock: Int, wsStatus: Str });
            *)
            orbitAsBuilt_orbitProtocol_cq ==
              orbitAsBuilt_orbitProtocol_clients[
                orbitAsBuilt_orbitProtocol_q_844
              ]
            IN
            IF orbitAsBuilt_orbitProtocol_q_844
                = orbitAsBuilt_orbitProtocol_owner
              /\ (orbitAsBuilt_orbitProtocol_cq)["sock"]
                = orbitAsBuilt_orbitProtocol_s_956
            THEN [
              [
                [
                  (orbitAsBuilt_orbitProtocol_cq) EXCEPT
                    !["wsStatus"] = "offline"
                ] EXCEPT
                  !["sock"] = 0
              ] EXCEPT
                !["knownPeers"] = {}
            ]
            ELSE IF orbitAsBuilt_orbitProtocol_owner /= ""
              /\ (orbitAsBuilt_orbitProtocol_cq)["wsStatus"] = "live"
            THEN [
              (orbitAsBuilt_orbitProtocol_cq) EXCEPT
                !["knownPeers"] =
                  (orbitAsBuilt_orbitProtocol_cq)["knownPeers"]
                    \ {(orbitAsBuilt_orbitProtocol_owner)}
            ]
            ELSE orbitAsBuilt_orbitProtocol_cq
        ]
      /\ orbitAsBuilt_orbitProtocol_media'
        := [
          orbitAsBuilt_orbitProtocol_pair_908 \in
            orbitAsBuilt_orbitProtocol_allPairs |->
            LET (*
              @type: (() => { offerEpoch: Int, pendingOfferEpoch: Int, state: Str });
            *)
            orbitAsBuilt_orbitProtocol_m ==
              orbitAsBuilt_orbitProtocol_media[
                orbitAsBuilt_orbitProtocol_pair_908
              ]
            IN
            IF orbitAsBuilt_orbitProtocol_pair_908[1]
                = orbitAsBuilt_orbitProtocol_owner
              /\ orbitAsBuilt_orbitProtocol_clients[
                (orbitAsBuilt_orbitProtocol_owner)
              ][
                "sock"
              ]
                = orbitAsBuilt_orbitProtocol_s_956
            THEN [state |-> "none", offerEpoch |-> 0, pendingOfferEpoch |-> 0]
            ELSE IF orbitAsBuilt_orbitProtocol_pair_908[2]
              = orbitAsBuilt_orbitProtocol_owner
            THEN LET (*
              @type: (() => Bool);
            *)
            orbitAsBuilt_orbitProtocol_hadPc ==
              (orbitAsBuilt_orbitProtocol_m)["state"] /= "none"
            IN
            LET (*
              @type: (() => Bool);
            *)
            orbitAsBuilt_orbitProtocol_clearPending ==
              orbitAsBuilt_orbitProtocol_hadPc
                \/ orbitAsBuilt_orbitProtocol_hasFix("clearPendingOnLeave")
            IN
            [state |-> "none",
              offerEpoch |-> 0,
              pendingOfferEpoch |->
                IF orbitAsBuilt_orbitProtocol_clearPending
                THEN 0
                ELSE (orbitAsBuilt_orbitProtocol_m)["pendingOfferEpoch"]]
            ELSE orbitAsBuilt_orbitProtocol_m
        ]
      /\ orbitAsBuilt_orbitProtocol_nextSock'
        := orbitAsBuilt_orbitProtocol_nextSock
      /\ orbitAsBuilt_orbitProtocol_nextEventId'
        := orbitAsBuilt_orbitProtocol_nextEventId
      /\ orbitAsBuilt_orbitProtocol_roomMessages'
        := orbitAsBuilt_orbitProtocol_roomMessages
      /\ orbitAsBuilt_orbitProtocol_hibernatedCount'
        := orbitAsBuilt_orbitProtocol_hibernatedCount
      /\ orbitAsBuilt_orbitProtocol_wireOffers'
        := orbitAsBuilt_orbitProtocol_wireOffers
      /\ orbitAsBuilt_orbitProtocol_nearbyDeliveries'
        := orbitAsBuilt_orbitProtocol_nearbyDeliveries
      /\ orbitAsBuilt_orbitProtocol_signalRelays'
        := orbitAsBuilt_orbitProtocol_signalRelays
      /\ orbitAsBuilt_orbitProtocol_pushEvents'
        := orbitAsBuilt_orbitProtocol_pushEvents
      /\ orbitAsBuilt_orbitProtocol_staleOfferApplied'
        := orbitAsBuilt_orbitProtocol_staleOfferApplied
      /\ orbitAsBuilt_orbitProtocol_act'
        := [kind |-> "serverDropSocket",
          actor |-> orbitAsBuilt_orbitProtocol_owner,
          target |-> "",
          detail |-> "close"])

(*
  @type: ((Str) => Str);
*)
orbitAsBuilt_orbitProtocol_serverZoneOf(orbitAsBuilt_orbitProtocol_p_231) ==
  IF orbitAsBuilt_orbitProtocol_serverHasPeer(orbitAsBuilt_orbitProtocol_p_231)
  THEN orbitAsBuilt_orbitProtocol_sessions[
    orbitAsBuilt_orbitProtocol_peersById[orbitAsBuilt_orbitProtocol_p_231]
  ][
    "zone"
  ]
  ELSE ""

(*
  @type: ((Str) => Bool);
*)
orbitAsBuilt_orbitProtocol_sendNearbyChat(orbitAsBuilt_orbitProtocol_p_1606) ==
  LET (*
    @type: (() => { avatarDirty: Bool, backgrounded: Bool, connEpoch: Int, knownPeers: Set(Str), localZone: Str, pushSubscribed: Bool, rtcReady: Bool, sock: Int, wsStatus: Str });
  *)
  orbitAsBuilt_orbitProtocol_c ==
    orbitAsBuilt_orbitProtocol_clients[orbitAsBuilt_orbitProtocol_p_1606]
  IN
  (orbitAsBuilt_orbitProtocol_c)["wsStatus"] = "live"
    /\ (orbitAsBuilt_orbitProtocol_c)["sock"]
      \in DOMAIN orbitAsBuilt_orbitProtocol_sessions
    /\ (LET (*
      @type: (() => Int);
    *)
    orbitAsBuilt_orbitProtocol_eid == orbitAsBuilt_orbitProtocol_nextEventId
    IN
    LET (*
      @type: (() => { epoch: Int, owner: Str, zone: Str });
    *)
    orbitAsBuilt_orbitProtocol_s ==
      orbitAsBuilt_orbitProtocol_sessions[
        (orbitAsBuilt_orbitProtocol_c)["sock"]
      ]
    IN
    LET (*
      @type: (() => Str);
    *)
    orbitAsBuilt_orbitProtocol_effectiveSenderServerZone ==
      IF orbitAsBuilt_orbitProtocol_hasFix("flushAvatarBeforeNearby")
      THEN (orbitAsBuilt_orbitProtocol_c)["localZone"]
      ELSE (orbitAsBuilt_orbitProtocol_s)["zone"]
    IN
    LET (*
      @type: (() => (Int -> { epoch: Int, owner: Str, zone: Str }));
    *)
    orbitAsBuilt_orbitProtocol_nextSessions ==
      IF orbitAsBuilt_orbitProtocol_hasFix("flushAvatarBeforeNearby")
      THEN LET (*
        @type: (() => (Int -> { epoch: Int, owner: Str, zone: Str }));
      *)
      __quint_var27 == orbitAsBuilt_orbitProtocol_sessions
      IN
      LET (*@type: (() => Set(Int)); *) __quint_var28 == DOMAIN __quint_var27 IN
      [
        __quint_var29 \in
          {(orbitAsBuilt_orbitProtocol_c)["sock"]} \union __quint_var28 |->
          IF __quint_var29 = (orbitAsBuilt_orbitProtocol_c)["sock"]
          THEN [
            (orbitAsBuilt_orbitProtocol_s) EXCEPT
              !["zone"] = (orbitAsBuilt_orbitProtocol_c)["localZone"]
          ]
          ELSE (__quint_var27)[__quint_var29]
      ]
      ELSE orbitAsBuilt_orbitProtocol_sessions
    IN
    LET (*
      @type: (() => (Str -> { avatarDirty: Bool, backgrounded: Bool, connEpoch: Int, knownPeers: Set(Str), localZone: Str, pushSubscribed: Bool, rtcReady: Bool, sock: Int, wsStatus: Str }));
    *)
    orbitAsBuilt_orbitProtocol_nextClients ==
      IF orbitAsBuilt_orbitProtocol_hasFix("flushAvatarBeforeNearby")
      THEN LET (*
        @type: (() => (Str -> { avatarDirty: Bool, backgrounded: Bool, connEpoch: Int, knownPeers: Set(Str), localZone: Str, pushSubscribed: Bool, rtcReady: Bool, sock: Int, wsStatus: Str }));
      *)
      __quint_var30 == orbitAsBuilt_orbitProtocol_clients
      IN
      LET (*@type: (() => Set(Str)); *) __quint_var31 == DOMAIN __quint_var30 IN
      [
        __quint_var32 \in
          {orbitAsBuilt_orbitProtocol_p_1606} \union __quint_var31 |->
          IF __quint_var32 = orbitAsBuilt_orbitProtocol_p_1606
          THEN [
            (orbitAsBuilt_orbitProtocol_c) EXCEPT
              !["avatarDirty"] = FALSE
          ]
          ELSE (__quint_var30)[__quint_var32]
      ]
      ELSE orbitAsBuilt_orbitProtocol_clients
    IN
    LET (*
      @type: (() => Set(Str));
    *)
    orbitAsBuilt_orbitProtocol_recipients ==
      {
        orbitAsBuilt_orbitProtocol_q_1515 \in orbitAsBuilt_orbitProtocol_PEERS:
          LET (*
            @type: (() => { avatarDirty: Bool, backgrounded: Bool, connEpoch: Int, knownPeers: Set(Str), localZone: Str, pushSubscribed: Bool, rtcReady: Bool, sock: Int, wsStatus: Str });
          *)
          orbitAsBuilt_orbitProtocol_cq ==
            (orbitAsBuilt_orbitProtocol_nextClients)[
              orbitAsBuilt_orbitProtocol_q_1515
            ]
          IN
          LET (*
            @type: (() => Int);
          *)
          orbitAsBuilt_orbitProtocol_sq ==
            orbitAsBuilt_orbitProtocol_peersById[
              orbitAsBuilt_orbitProtocol_q_1515
            ]
          IN
          (((orbitAsBuilt_orbitProtocol_q_1515
                    /= orbitAsBuilt_orbitProtocol_p_1606
                  /\ (orbitAsBuilt_orbitProtocol_cq)["wsStatus"] = "live")
                /\ orbitAsBuilt_orbitProtocol_sq /= 0)
              /\ orbitAsBuilt_orbitProtocol_canHear((orbitAsBuilt_orbitProtocol_effectiveSenderServerZone),
              (orbitAsBuilt_orbitProtocol_nextSessions)[
                (orbitAsBuilt_orbitProtocol_sq)
              ][
                "zone"
              ]))
            /\ (~(orbitAsBuilt_orbitProtocol_hasFix("flushAvatarBeforeNearby"))
              \/ orbitAsBuilt_orbitProtocol_canHear((orbitAsBuilt_orbitProtocol_c)[
                "localZone"
              ], (orbitAsBuilt_orbitProtocol_cq)["localZone"]))
      }
    IN
    LET (*
      @type: (() => Set({ eventId: Int, receiver: Str, receiverLocalZoneAtRecv: Str, sender: Str, senderLocalZoneAtSend: Str }));
    *)
    orbitAsBuilt_orbitProtocol_deliveries ==
      {
        ([eventId |-> orbitAsBuilt_orbitProtocol_eid,
          sender |-> orbitAsBuilt_orbitProtocol_p_1606,
          receiver |-> orbitAsBuilt_orbitProtocol_q_1537,
          senderLocalZoneAtSend |-> (orbitAsBuilt_orbitProtocol_c)["localZone"],
          receiverLocalZoneAtRecv |->
            (orbitAsBuilt_orbitProtocol_nextClients)[
              orbitAsBuilt_orbitProtocol_q_1537
            ][
              "localZone"
            ]]):
          orbitAsBuilt_orbitProtocol_q_1537 \in
            orbitAsBuilt_orbitProtocol_recipients
      }
    IN
    orbitAsBuilt_orbitProtocol_nextEventId'
        := orbitAsBuilt_orbitProtocol_nextEventId + 1
      /\ orbitAsBuilt_orbitProtocol_sessions'
        := orbitAsBuilt_orbitProtocol_nextSessions
      /\ orbitAsBuilt_orbitProtocol_clients'
        := orbitAsBuilt_orbitProtocol_nextClients
      /\ orbitAsBuilt_orbitProtocol_nearbyDeliveries'
        := orbitAsBuilt_orbitProtocol_nearbyDeliveries
          \union orbitAsBuilt_orbitProtocol_deliveries
      /\ orbitAsBuilt_orbitProtocol_nextSock'
        := orbitAsBuilt_orbitProtocol_nextSock
      /\ orbitAsBuilt_orbitProtocol_peersById'
        := orbitAsBuilt_orbitProtocol_peersById
      /\ orbitAsBuilt_orbitProtocol_roomMessages'
        := orbitAsBuilt_orbitProtocol_roomMessages
      /\ orbitAsBuilt_orbitProtocol_hibernatedCount'
        := orbitAsBuilt_orbitProtocol_hibernatedCount
      /\ orbitAsBuilt_orbitProtocol_media' := orbitAsBuilt_orbitProtocol_media
      /\ orbitAsBuilt_orbitProtocol_wireOffers'
        := orbitAsBuilt_orbitProtocol_wireOffers
      /\ orbitAsBuilt_orbitProtocol_signalRelays'
        := orbitAsBuilt_orbitProtocol_signalRelays
      /\ orbitAsBuilt_orbitProtocol_pushEvents'
        := orbitAsBuilt_orbitProtocol_pushEvents
      /\ orbitAsBuilt_orbitProtocol_staleOfferApplied'
        := orbitAsBuilt_orbitProtocol_staleOfferApplied
      /\ orbitAsBuilt_orbitProtocol_act'
        := [kind |-> "sendNearbyChat",
          actor |-> orbitAsBuilt_orbitProtocol_p_1606,
          target |-> "",
          detail |-> (orbitAsBuilt_orbitProtocol_c)["localZone"]])

(*
  @type: ((Str) => Bool);
*)
orbitAsBuilt_orbitProtocol_sendRoomChat(orbitAsBuilt_orbitProtocol_p_1778) ==
  LET (*
    @type: (() => { avatarDirty: Bool, backgrounded: Bool, connEpoch: Int, knownPeers: Set(Str), localZone: Str, pushSubscribed: Bool, rtcReady: Bool, sock: Int, wsStatus: Str });
  *)
  orbitAsBuilt_orbitProtocol_c ==
    orbitAsBuilt_orbitProtocol_clients[orbitAsBuilt_orbitProtocol_p_1778]
  IN
  LET (*
    @type: (() => Int);
  *)
  orbitAsBuilt_orbitProtocol_eid == orbitAsBuilt_orbitProtocol_nextEventId
  IN
  LET (*
    @type: (() => Set({ eventId: Int, kind: Str, source: Str, tag: Str, target: Str, wasReconnect: Bool }));
  *)
  orbitAsBuilt_orbitProtocol_webPushes ==
    {
      ([eventId |-> orbitAsBuilt_orbitProtocol_eid,
        target |-> orbitAsBuilt_orbitProtocol_q_1654,
        kind |-> "chat",
        source |-> "webpush",
        tag |->
          IF orbitAsBuilt_orbitProtocol_hasFix("dedupDesktopPush")
          THEN "chat-shared"
          ELSE "chat-server-ts",
        wasReconnect |-> FALSE]):
        orbitAsBuilt_orbitProtocol_q_1654 \in
          {
            orbitAsBuilt_orbitProtocol_q_1634 \in
              orbitAsBuilt_orbitProtocol_PEERS:
              (orbitAsBuilt_orbitProtocol_q_1634
                    /= orbitAsBuilt_orbitProtocol_p_1778
                  /\ orbitAsBuilt_orbitProtocol_clients[
                    orbitAsBuilt_orbitProtocol_q_1634
                  ][
                    "pushSubscribed"
                  ])
                /\ orbitAsBuilt_orbitProtocol_clients[
                  orbitAsBuilt_orbitProtocol_q_1634
                ][
                  "backgrounded"
                ]
          }
    }
  IN
  LET (*
    @type: (() => Set({ eventId: Int, kind: Str, source: Str, tag: Str, target: Str, wasReconnect: Bool }));
  *)
  orbitAsBuilt_orbitProtocol_localPushes ==
    {
      ([eventId |-> orbitAsBuilt_orbitProtocol_eid,
        target |-> orbitAsBuilt_orbitProtocol_q_1696,
        kind |-> "chat",
        source |-> "local",
        tag |->
          IF orbitAsBuilt_orbitProtocol_hasFix("dedupDesktopPush")
          THEN "chat-shared"
          ELSE "chat-client-ts",
        wasReconnect |-> FALSE]):
        orbitAsBuilt_orbitProtocol_q_1696 \in
          {
            orbitAsBuilt_orbitProtocol_q_1676 \in
              orbitAsBuilt_orbitProtocol_PEERS:
              (orbitAsBuilt_orbitProtocol_q_1676
                    /= orbitAsBuilt_orbitProtocol_p_1778
                  /\ orbitAsBuilt_orbitProtocol_clients[
                    orbitAsBuilt_orbitProtocol_q_1676
                  ][
                    "wsStatus"
                  ]
                    = "live")
                /\ orbitAsBuilt_orbitProtocol_clients[
                  orbitAsBuilt_orbitProtocol_q_1676
                ][
                  "backgrounded"
                ]
          }
    }
  IN
  (orbitAsBuilt_orbitProtocol_c)["wsStatus"] = "live"
    /\ (orbitAsBuilt_orbitProtocol_c)["sock"]
      \in DOMAIN orbitAsBuilt_orbitProtocol_sessions
    /\ orbitAsBuilt_orbitProtocol_nextEventId'
      := orbitAsBuilt_orbitProtocol_nextEventId + 1
    /\ orbitAsBuilt_orbitProtocol_roomMessages'
      := (IF orbitAsBuilt_orbitProtocol_roomMessages < 100
      THEN orbitAsBuilt_orbitProtocol_roomMessages + 1
      ELSE 100)
    /\ orbitAsBuilt_orbitProtocol_hibernatedCount'
      := orbitAsBuilt_orbitProtocol_hibernatedCount
    /\ orbitAsBuilt_orbitProtocol_pushEvents'
      := (orbitAsBuilt_orbitProtocol_pushEvents
        \union orbitAsBuilt_orbitProtocol_webPushes)
        \union orbitAsBuilt_orbitProtocol_localPushes
    /\ orbitAsBuilt_orbitProtocol_nextSock'
      := orbitAsBuilt_orbitProtocol_nextSock
    /\ orbitAsBuilt_orbitProtocol_sessions'
      := orbitAsBuilt_orbitProtocol_sessions
    /\ orbitAsBuilt_orbitProtocol_peersById'
      := orbitAsBuilt_orbitProtocol_peersById
    /\ orbitAsBuilt_orbitProtocol_clients' := orbitAsBuilt_orbitProtocol_clients
    /\ orbitAsBuilt_orbitProtocol_media' := orbitAsBuilt_orbitProtocol_media
    /\ orbitAsBuilt_orbitProtocol_wireOffers'
      := orbitAsBuilt_orbitProtocol_wireOffers
    /\ orbitAsBuilt_orbitProtocol_nearbyDeliveries'
      := orbitAsBuilt_orbitProtocol_nearbyDeliveries
    /\ orbitAsBuilt_orbitProtocol_signalRelays'
      := orbitAsBuilt_orbitProtocol_signalRelays
    /\ orbitAsBuilt_orbitProtocol_staleOfferApplied'
      := orbitAsBuilt_orbitProtocol_staleOfferApplied
    /\ orbitAsBuilt_orbitProtocol_act'
      := [kind |-> "sendRoomChat",
        actor |-> orbitAsBuilt_orbitProtocol_p_1778,
        target |-> "",
        detail |-> "room"]

(*
  @type: ((Str, Str) => Bool);
*)
orbitAsBuilt_orbitProtocol_mediaApplyError(orbitAsBuilt_orbitProtocol_p_2450, orbitAsBuilt_orbitProtocol_q_2450) ==
  LET (*
    @type: (() => { offerEpoch: Int, pendingOfferEpoch: Int, state: Str });
  *)
  orbitAsBuilt_orbitProtocol_mp ==
    orbitAsBuilt_orbitProtocol_media[
      <<orbitAsBuilt_orbitProtocol_p_2450, orbitAsBuilt_orbitProtocol_q_2450>>
    ]
  IN
  orbitAsBuilt_orbitProtocol_p_2450 /= orbitAsBuilt_orbitProtocol_q_2450
    /\ orbitAsBuilt_orbitProtocol_clients[orbitAsBuilt_orbitProtocol_p_2450][
      "wsStatus"
    ]
      = "live"
    /\ ((orbitAsBuilt_orbitProtocol_mp)["state"] = "offer_sent"
      \/ (orbitAsBuilt_orbitProtocol_mp)["state"] = "connected")
    /\ (IF orbitAsBuilt_orbitProtocol_hasFix("recoverMediaWedge")
    THEN orbitAsBuilt_orbitProtocol_media'
      := (LET (*
        @type: (() => (<<Str, Str>> -> { offerEpoch: Int, pendingOfferEpoch: Int, state: Str }));
      *)
      __quint_var57 ==
        LET (*
          @type: (() => (<<Str, Str>> -> { offerEpoch: Int, pendingOfferEpoch: Int, state: Str }));
        *)
        __quint_var54 == orbitAsBuilt_orbitProtocol_media
        IN
        LET (*
          @type: (() => Set(<<Str, Str>>));
        *)
        __quint_var55 == DOMAIN __quint_var54
        IN
        [
          __quint_var56 \in
            {<<
              orbitAsBuilt_orbitProtocol_p_2450, orbitAsBuilt_orbitProtocol_q_2450
            >>}
              \union __quint_var55 |->
            IF __quint_var56
              = <<
                orbitAsBuilt_orbitProtocol_p_2450, orbitAsBuilt_orbitProtocol_q_2450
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
            orbitAsBuilt_orbitProtocol_q_2450, orbitAsBuilt_orbitProtocol_p_2450
          >>}
            \union __quint_var58 |->
          IF __quint_var59
            = <<
              orbitAsBuilt_orbitProtocol_q_2450, orbitAsBuilt_orbitProtocol_p_2450
            >>
          THEN [state |-> "none", offerEpoch |-> 0, pendingOfferEpoch |-> 0]
          ELSE (__quint_var57)[__quint_var59]
      ])
    ELSE orbitAsBuilt_orbitProtocol_media'
      := (LET (*
        @type: (() => (<<Str, Str>> -> { offerEpoch: Int, pendingOfferEpoch: Int, state: Str }));
      *)
      __quint_var60 == orbitAsBuilt_orbitProtocol_media
      IN
      LET (*
        @type: (() => Set(<<Str, Str>>));
      *)
      __quint_var61 == DOMAIN __quint_var60
      IN
      [
        __quint_var62 \in
          {<<
            orbitAsBuilt_orbitProtocol_p_2450, orbitAsBuilt_orbitProtocol_q_2450
          >>}
            \union __quint_var61 |->
          IF __quint_var62
            = <<
              orbitAsBuilt_orbitProtocol_p_2450, orbitAsBuilt_orbitProtocol_q_2450
            >>
          THEN [state |-> "error_closed",
            offerEpoch |-> 0,
            pendingOfferEpoch |-> 0]
          ELSE (__quint_var60)[__quint_var62]
      ]))
    /\ orbitAsBuilt_orbitProtocol_nextSock'
      := orbitAsBuilt_orbitProtocol_nextSock
    /\ orbitAsBuilt_orbitProtocol_nextEventId'
      := orbitAsBuilt_orbitProtocol_nextEventId
    /\ orbitAsBuilt_orbitProtocol_sessions'
      := orbitAsBuilt_orbitProtocol_sessions
    /\ orbitAsBuilt_orbitProtocol_peersById'
      := orbitAsBuilt_orbitProtocol_peersById
    /\ orbitAsBuilt_orbitProtocol_roomMessages'
      := orbitAsBuilt_orbitProtocol_roomMessages
    /\ orbitAsBuilt_orbitProtocol_hibernatedCount'
      := orbitAsBuilt_orbitProtocol_hibernatedCount
    /\ orbitAsBuilt_orbitProtocol_clients' := orbitAsBuilt_orbitProtocol_clients
    /\ orbitAsBuilt_orbitProtocol_wireOffers'
      := orbitAsBuilt_orbitProtocol_wireOffers
    /\ orbitAsBuilt_orbitProtocol_nearbyDeliveries'
      := orbitAsBuilt_orbitProtocol_nearbyDeliveries
    /\ orbitAsBuilt_orbitProtocol_signalRelays'
      := orbitAsBuilt_orbitProtocol_signalRelays
    /\ orbitAsBuilt_orbitProtocol_pushEvents'
      := orbitAsBuilt_orbitProtocol_pushEvents
    /\ orbitAsBuilt_orbitProtocol_staleOfferApplied'
      := orbitAsBuilt_orbitProtocol_staleOfferApplied
    /\ orbitAsBuilt_orbitProtocol_act'
      := [kind |-> "mediaApplyError",
        actor |-> orbitAsBuilt_orbitProtocol_p_2450,
        target |-> orbitAsBuilt_orbitProtocol_q_2450,
        detail |-> "closePeer"]

(*
  @type: (() => Bool);
*)
orbitAsBuilt_orbitProtocol_noPermanentMediaWedge ==
  \A orbitAsBuilt_orbitProtocol_pair_2802 \in orbitAsBuilt_orbitProtocol_allPairs:
    LET (*
      @type: (() => Str);
    *)
    orbitAsBuilt_orbitProtocol_a == orbitAsBuilt_orbitProtocol_pair_2802[1]
    IN
    LET (*
      @type: (() => Str);
    *)
    orbitAsBuilt_orbitProtocol_b == orbitAsBuilt_orbitProtocol_pair_2802[2]
    IN
    LET (*
      @type: (() => { offerEpoch: Int, pendingOfferEpoch: Int, state: Str });
    *)
    orbitAsBuilt_orbitProtocol_ma ==
      orbitAsBuilt_orbitProtocol_media[
        <<(orbitAsBuilt_orbitProtocol_a), (orbitAsBuilt_orbitProtocol_b)>>
      ]
    IN
    LET (*
      @type: (() => { offerEpoch: Int, pendingOfferEpoch: Int, state: Str });
    *)
    orbitAsBuilt_orbitProtocol_mb ==
      orbitAsBuilt_orbitProtocol_media[
        <<(orbitAsBuilt_orbitProtocol_b), (orbitAsBuilt_orbitProtocol_a)>>
      ]
    IN
    LET (*
      @type: (() => { avatarDirty: Bool, backgrounded: Bool, connEpoch: Int, knownPeers: Set(Str), localZone: Str, pushSubscribed: Bool, rtcReady: Bool, sock: Int, wsStatus: Str });
    *)
    orbitAsBuilt_orbitProtocol_ca ==
      orbitAsBuilt_orbitProtocol_clients[(orbitAsBuilt_orbitProtocol_a)]
    IN
    LET (*
      @type: (() => { avatarDirty: Bool, backgrounded: Bool, connEpoch: Int, knownPeers: Set(Str), localZone: Str, pushSubscribed: Bool, rtcReady: Bool, sock: Int, wsStatus: Str });
    *)
    orbitAsBuilt_orbitProtocol_cb ==
      orbitAsBuilt_orbitProtocol_clients[(orbitAsBuilt_orbitProtocol_b)]
    IN
    LET (*
      @type: (() => Bool);
    *)
    orbitAsBuilt_orbitProtocol_bothLiveInRange ==
      ((((((((orbitAsBuilt_orbitProtocol_ca)["wsStatus"] = "live"
                      /\ (orbitAsBuilt_orbitProtocol_cb)["wsStatus"] = "live")
                    /\ (orbitAsBuilt_orbitProtocol_ca)["rtcReady"])
                  /\ (orbitAsBuilt_orbitProtocol_cb)["rtcReady"])
                /\ orbitAsBuilt_orbitProtocol_b
                  \in (orbitAsBuilt_orbitProtocol_ca)["knownPeers"])
              /\ orbitAsBuilt_orbitProtocol_a
                \in (orbitAsBuilt_orbitProtocol_cb)["knownPeers"])
            /\ orbitAsBuilt_orbitProtocol_canHear((orbitAsBuilt_orbitProtocol_ca)[
              "localZone"
            ], (orbitAsBuilt_orbitProtocol_cb)["localZone"]))
          /\ ~((orbitAsBuilt_orbitProtocol_ca)["avatarDirty"]))
        /\ ~((orbitAsBuilt_orbitProtocol_cb)["avatarDirty"])
    IN
    LET (*
      @type: (() => Bool);
    *)
    orbitAsBuilt_orbitProtocol_offerInFlight ==
      \E orbitAsBuilt_orbitProtocol_o_2749 \in orbitAsBuilt_orbitProtocol_wireOffers:
        orbitAsBuilt_orbitProtocol_o_2749["fromPeer"]
            = orbitAsBuilt_orbitProtocol_a
          /\ orbitAsBuilt_orbitProtocol_o_2749["toPeer"]
            = orbitAsBuilt_orbitProtocol_b
    IN
    LET (*
      @type: (() => Bool);
    *)
    orbitAsBuilt_orbitProtocol_stuckAsymmetric ==
      ((((orbitAsBuilt_orbitProtocol_isInitiator((orbitAsBuilt_orbitProtocol_a),
                (orbitAsBuilt_orbitProtocol_b))
                /\ orbitAsBuilt_orbitProtocol_bothLiveInRange)
              /\ ((orbitAsBuilt_orbitProtocol_ma)["state"] = "connected"
                \/ (orbitAsBuilt_orbitProtocol_ma)["state"] = "offer_sent"))
            /\ (orbitAsBuilt_orbitProtocol_mb)["state"] = "none")
          /\ (orbitAsBuilt_orbitProtocol_mb)["pendingOfferEpoch"] = 0)
        /\ ~orbitAsBuilt_orbitProtocol_offerInFlight
    IN
    (orbitAsBuilt_orbitProtocol_ma)["state"] /= "error_closed"
      /\ ~orbitAsBuilt_orbitProtocol_stuckAsymmetric

(*
  @type: (() => Bool);
*)
q_init == orbitAsBuilt_orbitProtocol_init

(*
  @type: ((Str, Str) => Bool);
*)
orbitAsBuilt_orbitProtocol_moveLocal(orbitAsBuilt_orbitProtocol_p_1157, orbitAsBuilt_orbitProtocol_z_1157) ==
  LET (*
    @type: (() => { avatarDirty: Bool, backgrounded: Bool, connEpoch: Int, knownPeers: Set(Str), localZone: Str, pushSubscribed: Bool, rtcReady: Bool, sock: Int, wsStatus: Str });
  *)
  orbitAsBuilt_orbitProtocol_c ==
    orbitAsBuilt_orbitProtocol_clients[orbitAsBuilt_orbitProtocol_p_1157]
  IN
  (orbitAsBuilt_orbitProtocol_c)["localZone"]
      /= orbitAsBuilt_orbitProtocol_z_1157
    /\ orbitAsBuilt_orbitProtocol_clients'
      := (LET (*
        @type: (() => (Str -> { avatarDirty: Bool, backgrounded: Bool, connEpoch: Int, knownPeers: Set(Str), localZone: Str, pushSubscribed: Bool, rtcReady: Bool, sock: Int, wsStatus: Str }));
      *)
      __quint_var12 == orbitAsBuilt_orbitProtocol_clients
      IN
      LET (*@type: (() => Set(Str)); *) __quint_var13 == DOMAIN __quint_var12 IN
      [
        __quint_var14 \in
          {orbitAsBuilt_orbitProtocol_p_1157} \union __quint_var13 |->
          IF __quint_var14 = orbitAsBuilt_orbitProtocol_p_1157
          THEN [
            [
              (orbitAsBuilt_orbitProtocol_c) EXCEPT
                !["localZone"] = orbitAsBuilt_orbitProtocol_z_1157
            ] EXCEPT
              !["avatarDirty"] =
                (orbitAsBuilt_orbitProtocol_c)["wsStatus"] = "live"
          ]
          ELSE (__quint_var12)[__quint_var14]
      ])
    /\ orbitAsBuilt_orbitProtocol_media'
      := [
        orbitAsBuilt_orbitProtocol_pair_1107 \in
          orbitAsBuilt_orbitProtocol_allPairs |->
          IF orbitAsBuilt_orbitProtocol_pair_1107[1]
              = orbitAsBuilt_orbitProtocol_p_1157
            /\ ~(orbitAsBuilt_orbitProtocol_canHear(orbitAsBuilt_orbitProtocol_z_1157,
            (orbitAsBuilt_orbitProtocol_serverZoneOf(orbitAsBuilt_orbitProtocol_pair_1107[
              2
            ]))))
          THEN [state |-> "none", offerEpoch |-> 0, pendingOfferEpoch |-> 0]
          ELSE orbitAsBuilt_orbitProtocol_media[
            orbitAsBuilt_orbitProtocol_pair_1107
          ]
      ]
    /\ orbitAsBuilt_orbitProtocol_nextSock'
      := orbitAsBuilt_orbitProtocol_nextSock
    /\ orbitAsBuilt_orbitProtocol_nextEventId'
      := orbitAsBuilt_orbitProtocol_nextEventId
    /\ orbitAsBuilt_orbitProtocol_sessions'
      := orbitAsBuilt_orbitProtocol_sessions
    /\ orbitAsBuilt_orbitProtocol_peersById'
      := orbitAsBuilt_orbitProtocol_peersById
    /\ orbitAsBuilt_orbitProtocol_roomMessages'
      := orbitAsBuilt_orbitProtocol_roomMessages
    /\ orbitAsBuilt_orbitProtocol_hibernatedCount'
      := orbitAsBuilt_orbitProtocol_hibernatedCount
    /\ orbitAsBuilt_orbitProtocol_wireOffers'
      := orbitAsBuilt_orbitProtocol_wireOffers
    /\ orbitAsBuilt_orbitProtocol_nearbyDeliveries'
      := orbitAsBuilt_orbitProtocol_nearbyDeliveries
    /\ orbitAsBuilt_orbitProtocol_signalRelays'
      := orbitAsBuilt_orbitProtocol_signalRelays
    /\ orbitAsBuilt_orbitProtocol_pushEvents'
      := orbitAsBuilt_orbitProtocol_pushEvents
    /\ orbitAsBuilt_orbitProtocol_staleOfferApplied'
      := orbitAsBuilt_orbitProtocol_staleOfferApplied
    /\ orbitAsBuilt_orbitProtocol_act'
      := [kind |-> "moveLocal",
        actor |-> orbitAsBuilt_orbitProtocol_p_1157,
        target |-> "",
        detail |-> orbitAsBuilt_orbitProtocol_z_1157]

(*
  @type: ((Str, Str) => Bool);
*)
orbitAsBuilt_orbitProtocol_initiatorSendOffer(orbitAsBuilt_orbitProtocol_a_1948,
orbitAsBuilt_orbitProtocol_b_1948) ==
  LET (*
    @type: (() => { avatarDirty: Bool, backgrounded: Bool, connEpoch: Int, knownPeers: Set(Str), localZone: Str, pushSubscribed: Bool, rtcReady: Bool, sock: Int, wsStatus: Str });
  *)
  orbitAsBuilt_orbitProtocol_ca ==
    orbitAsBuilt_orbitProtocol_clients[orbitAsBuilt_orbitProtocol_a_1948]
  IN
  LET (*
    @type: (() => { avatarDirty: Bool, backgrounded: Bool, connEpoch: Int, knownPeers: Set(Str), localZone: Str, pushSubscribed: Bool, rtcReady: Bool, sock: Int, wsStatus: Str });
  *)
  orbitAsBuilt_orbitProtocol_cb ==
    orbitAsBuilt_orbitProtocol_clients[orbitAsBuilt_orbitProtocol_b_1948]
  IN
  LET (*
    @type: (() => { offerEpoch: Int, pendingOfferEpoch: Int, state: Str });
  *)
  orbitAsBuilt_orbitProtocol_ma ==
    orbitAsBuilt_orbitProtocol_media[
      <<orbitAsBuilt_orbitProtocol_a_1948, orbitAsBuilt_orbitProtocol_b_1948>>
    ]
  IN
  LET (*
    @type: (() => Str);
  *)
  orbitAsBuilt_orbitProtocol_srvZa ==
    orbitAsBuilt_orbitProtocol_serverZoneOf(orbitAsBuilt_orbitProtocol_a_1948)
  IN
  LET (*
    @type: (() => Str);
  *)
  orbitAsBuilt_orbitProtocol_srvZb ==
    orbitAsBuilt_orbitProtocol_serverZoneOf(orbitAsBuilt_orbitProtocol_b_1948)
  IN
  LET (*
    @type: (() => Bool);
  *)
  orbitAsBuilt_orbitProtocol_serverAllows ==
    (orbitAsBuilt_orbitProtocol_serverHasPeer(orbitAsBuilt_orbitProtocol_a_1948)
        /\ orbitAsBuilt_orbitProtocol_serverHasPeer(orbitAsBuilt_orbitProtocol_b_1948))
      /\ (~(orbitAsBuilt_orbitProtocol_hasFix("serverGateSignal"))
        \/ orbitAsBuilt_orbitProtocol_canHear((orbitAsBuilt_orbitProtocol_srvZa),
        (orbitAsBuilt_orbitProtocol_srvZb)))
  IN
  orbitAsBuilt_orbitProtocol_a_1948 /= orbitAsBuilt_orbitProtocol_b_1948
    /\ orbitAsBuilt_orbitProtocol_isInitiator(orbitAsBuilt_orbitProtocol_a_1948,
    orbitAsBuilt_orbitProtocol_b_1948)
    /\ (orbitAsBuilt_orbitProtocol_ca)["wsStatus"] = "live"
    /\ (orbitAsBuilt_orbitProtocol_ca)["rtcReady"]
    /\ orbitAsBuilt_orbitProtocol_b_1948
      \in (orbitAsBuilt_orbitProtocol_ca)["knownPeers"]
    /\ orbitAsBuilt_orbitProtocol_canHear((orbitAsBuilt_orbitProtocol_ca)[
      "localZone"
    ], (orbitAsBuilt_orbitProtocol_srvZb))
    /\ (orbitAsBuilt_orbitProtocol_ma)["state"] = "none"
    /\ orbitAsBuilt_orbitProtocol_media'
      := (LET (*
        @type: (() => (<<Str, Str>> -> { offerEpoch: Int, pendingOfferEpoch: Int, state: Str }));
      *)
      __quint_var33 == orbitAsBuilt_orbitProtocol_media
      IN
      LET (*
        @type: (() => Set(<<Str, Str>>));
      *)
      __quint_var34 == DOMAIN __quint_var33
      IN
      [
        __quint_var35 \in
          {<<
            orbitAsBuilt_orbitProtocol_a_1948, orbitAsBuilt_orbitProtocol_b_1948
          >>}
            \union __quint_var34 |->
          IF __quint_var35
            = <<
              orbitAsBuilt_orbitProtocol_a_1948, orbitAsBuilt_orbitProtocol_b_1948
            >>
          THEN [
            [ (orbitAsBuilt_orbitProtocol_ma) EXCEPT !["state"] = "offer_sent" ]
              EXCEPT
              !["offerEpoch"] = (orbitAsBuilt_orbitProtocol_ca)["connEpoch"]
          ]
          ELSE (__quint_var33)[__quint_var35]
      ])
    /\ orbitAsBuilt_orbitProtocol_wireOffers'
      := (IF orbitAsBuilt_orbitProtocol_serverAllows
      THEN orbitAsBuilt_orbitProtocol_wireOffers
        \union {[fromPeer |-> orbitAsBuilt_orbitProtocol_a_1948,
          toPeer |-> orbitAsBuilt_orbitProtocol_b_1948,
          epoch |-> (orbitAsBuilt_orbitProtocol_ca)["connEpoch"]]}
      ELSE orbitAsBuilt_orbitProtocol_wireOffers)
    /\ orbitAsBuilt_orbitProtocol_signalRelays'
      := (IF orbitAsBuilt_orbitProtocol_serverAllows
      THEN orbitAsBuilt_orbitProtocol_signalRelays
        \union {[fromPeer |-> orbitAsBuilt_orbitProtocol_a_1948,
          toPeer |-> orbitAsBuilt_orbitProtocol_b_1948,
          fromServerZone |-> orbitAsBuilt_orbitProtocol_srvZa,
          toServerZone |-> orbitAsBuilt_orbitProtocol_srvZb]}
      ELSE orbitAsBuilt_orbitProtocol_signalRelays)
    /\ orbitAsBuilt_orbitProtocol_nextSock'
      := orbitAsBuilt_orbitProtocol_nextSock
    /\ orbitAsBuilt_orbitProtocol_nextEventId'
      := orbitAsBuilt_orbitProtocol_nextEventId
    /\ orbitAsBuilt_orbitProtocol_sessions'
      := orbitAsBuilt_orbitProtocol_sessions
    /\ orbitAsBuilt_orbitProtocol_peersById'
      := orbitAsBuilt_orbitProtocol_peersById
    /\ orbitAsBuilt_orbitProtocol_roomMessages'
      := orbitAsBuilt_orbitProtocol_roomMessages
    /\ orbitAsBuilt_orbitProtocol_hibernatedCount'
      := orbitAsBuilt_orbitProtocol_hibernatedCount
    /\ orbitAsBuilt_orbitProtocol_clients' := orbitAsBuilt_orbitProtocol_clients
    /\ orbitAsBuilt_orbitProtocol_nearbyDeliveries'
      := orbitAsBuilt_orbitProtocol_nearbyDeliveries
    /\ orbitAsBuilt_orbitProtocol_pushEvents'
      := orbitAsBuilt_orbitProtocol_pushEvents
    /\ orbitAsBuilt_orbitProtocol_staleOfferApplied'
      := orbitAsBuilt_orbitProtocol_staleOfferApplied
    /\ orbitAsBuilt_orbitProtocol_act'
      := [kind |-> "initiatorSendOffer",
        actor |-> orbitAsBuilt_orbitProtocol_a_1948,
        target |-> orbitAsBuilt_orbitProtocol_b_1948,
        detail |-> (orbitAsBuilt_orbitProtocol_ca)["localZone"]]

(*
  @type: ((Str, Str, Int) => Bool);
*)
orbitAsBuilt_orbitProtocol_politeReceiveOffer(orbitAsBuilt_orbitProtocol_b_2147,
orbitAsBuilt_orbitProtocol_a_2147, orbitAsBuilt_orbitProtocol_offerEp_2147) ==
  LET (*
    @type: (() => { avatarDirty: Bool, backgrounded: Bool, connEpoch: Int, knownPeers: Set(Str), localZone: Str, pushSubscribed: Bool, rtcReady: Bool, sock: Int, wsStatus: Str });
  *)
  orbitAsBuilt_orbitProtocol_cb ==
    orbitAsBuilt_orbitProtocol_clients[orbitAsBuilt_orbitProtocol_b_2147]
  IN
  LET (*
    @type: (() => { offerEpoch: Int, pendingOfferEpoch: Int, state: Str });
  *)
  orbitAsBuilt_orbitProtocol_mb ==
    orbitAsBuilt_orbitProtocol_media[
      <<orbitAsBuilt_orbitProtocol_b_2147, orbitAsBuilt_orbitProtocol_a_2147>>
    ]
  IN
  LET (*
    @type: (() => { offerEpoch: Int, pendingOfferEpoch: Int, state: Str });
  *)
  orbitAsBuilt_orbitProtocol_ma ==
    orbitAsBuilt_orbitProtocol_media[
      <<orbitAsBuilt_orbitProtocol_a_2147, orbitAsBuilt_orbitProtocol_b_2147>>
    ]
  IN
  LET (*
    @type: (() => Str);
  *)
  orbitAsBuilt_orbitProtocol_srvZa ==
    orbitAsBuilt_orbitProtocol_serverZoneOf(orbitAsBuilt_orbitProtocol_a_2147)
  IN
  LET (*
    @type: (() => { epoch: Int, fromPeer: Str, toPeer: Str });
  *)
  orbitAsBuilt_orbitProtocol_offerMsg ==
    [fromPeer |-> orbitAsBuilt_orbitProtocol_a_2147,
      toPeer |-> orbitAsBuilt_orbitProtocol_b_2147,
      epoch |-> orbitAsBuilt_orbitProtocol_offerEp_2147]
  IN
  LET (*
    @type: (() => Bool);
  *)
  orbitAsBuilt_orbitProtocol_inRangeAtPolite ==
    orbitAsBuilt_orbitProtocol_a_2147
        \in (orbitAsBuilt_orbitProtocol_cb)["knownPeers"]
      /\ orbitAsBuilt_orbitProtocol_canHear((orbitAsBuilt_orbitProtocol_cb)[
        "localZone"
      ], (orbitAsBuilt_orbitProtocol_srvZa))
  IN
  LET (*
    @type: (() => Bool);
  *)
  orbitAsBuilt_orbitProtocol_canApplyNow ==
    (orbitAsBuilt_orbitProtocol_cb)["rtcReady"]
      /\ orbitAsBuilt_orbitProtocol_inRangeAtPolite
  IN
  LET (*
    @type: (() => Bool);
  *)
  orbitAsBuilt_orbitProtocol_isStale ==
    orbitAsBuilt_orbitProtocol_offerEp_2147
      < orbitAsBuilt_orbitProtocol_clients[orbitAsBuilt_orbitProtocol_a_2147][
        "connEpoch"
      ]
  IN
  orbitAsBuilt_orbitProtocol_offerMsg \in orbitAsBuilt_orbitProtocol_wireOffers
    /\ (orbitAsBuilt_orbitProtocol_cb)["wsStatus"] = "live"
    /\ orbitAsBuilt_orbitProtocol_wireOffers'
      := orbitAsBuilt_orbitProtocol_wireOffers
        \ {(orbitAsBuilt_orbitProtocol_offerMsg)}
    /\ (IF orbitAsBuilt_orbitProtocol_hasFix("clearPendingOnLeave")
      /\ orbitAsBuilt_orbitProtocol_isStale
    THEN orbitAsBuilt_orbitProtocol_media' := orbitAsBuilt_orbitProtocol_media
      /\ orbitAsBuilt_orbitProtocol_staleOfferApplied'
        := orbitAsBuilt_orbitProtocol_staleOfferApplied
    ELSE IF orbitAsBuilt_orbitProtocol_canApplyNow
    THEN orbitAsBuilt_orbitProtocol_media'
        := (LET (*
          @type: (() => (<<Str, Str>> -> { offerEpoch: Int, pendingOfferEpoch: Int, state: Str }));
        *)
        __quint_var39 ==
          LET (*
            @type: (() => (<<Str, Str>> -> { offerEpoch: Int, pendingOfferEpoch: Int, state: Str }));
          *)
          __quint_var36 == orbitAsBuilt_orbitProtocol_media
          IN
          LET (*
            @type: (() => Set(<<Str, Str>>));
          *)
          __quint_var37 == DOMAIN __quint_var36
          IN
          [
            __quint_var38 \in
              {<<
                orbitAsBuilt_orbitProtocol_b_2147, orbitAsBuilt_orbitProtocol_a_2147
              >>}
                \union __quint_var37 |->
              IF __quint_var38
                = <<
                  orbitAsBuilt_orbitProtocol_b_2147, orbitAsBuilt_orbitProtocol_a_2147
                >>
              THEN [state |-> "connected",
                offerEpoch |-> orbitAsBuilt_orbitProtocol_offerEp_2147,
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
              orbitAsBuilt_orbitProtocol_a_2147, orbitAsBuilt_orbitProtocol_b_2147
            >>}
              \union __quint_var40 |->
            IF __quint_var41
              = <<
                orbitAsBuilt_orbitProtocol_a_2147, orbitAsBuilt_orbitProtocol_b_2147
              >>
            THEN IF (orbitAsBuilt_orbitProtocol_ma)["state"] = "offer_sent"
              /\ (orbitAsBuilt_orbitProtocol_ma)["offerEpoch"]
                = orbitAsBuilt_orbitProtocol_offerEp_2147
            THEN [
              (orbitAsBuilt_orbitProtocol_ma) EXCEPT
                !["state"] = "connected"
            ]
            ELSE orbitAsBuilt_orbitProtocol_ma
            ELSE (__quint_var39)[__quint_var41]
        ])
      /\ orbitAsBuilt_orbitProtocol_staleOfferApplied'
        := (orbitAsBuilt_orbitProtocol_staleOfferApplied
          \/ orbitAsBuilt_orbitProtocol_isStale)
    ELSE orbitAsBuilt_orbitProtocol_media'
        := (LET (*
          @type: (() => (<<Str, Str>> -> { offerEpoch: Int, pendingOfferEpoch: Int, state: Str }));
        *)
        __quint_var42 == orbitAsBuilt_orbitProtocol_media
        IN
        LET (*
          @type: (() => Set(<<Str, Str>>));
        *)
        __quint_var43 == DOMAIN __quint_var42
        IN
        [
          __quint_var44 \in
            {<<
              orbitAsBuilt_orbitProtocol_b_2147, orbitAsBuilt_orbitProtocol_a_2147
            >>}
              \union __quint_var43 |->
            IF __quint_var44
              = <<
                orbitAsBuilt_orbitProtocol_b_2147, orbitAsBuilt_orbitProtocol_a_2147
              >>
            THEN [
              (orbitAsBuilt_orbitProtocol_mb) EXCEPT
                !["pendingOfferEpoch"] = orbitAsBuilt_orbitProtocol_offerEp_2147
            ]
            ELSE (__quint_var42)[__quint_var44]
        ])
      /\ orbitAsBuilt_orbitProtocol_staleOfferApplied'
        := orbitAsBuilt_orbitProtocol_staleOfferApplied)
    /\ orbitAsBuilt_orbitProtocol_nextSock'
      := orbitAsBuilt_orbitProtocol_nextSock
    /\ orbitAsBuilt_orbitProtocol_nextEventId'
      := orbitAsBuilt_orbitProtocol_nextEventId
    /\ orbitAsBuilt_orbitProtocol_sessions'
      := orbitAsBuilt_orbitProtocol_sessions
    /\ orbitAsBuilt_orbitProtocol_peersById'
      := orbitAsBuilt_orbitProtocol_peersById
    /\ orbitAsBuilt_orbitProtocol_roomMessages'
      := orbitAsBuilt_orbitProtocol_roomMessages
    /\ orbitAsBuilt_orbitProtocol_hibernatedCount'
      := orbitAsBuilt_orbitProtocol_hibernatedCount
    /\ orbitAsBuilt_orbitProtocol_clients' := orbitAsBuilt_orbitProtocol_clients
    /\ orbitAsBuilt_orbitProtocol_nearbyDeliveries'
      := orbitAsBuilt_orbitProtocol_nearbyDeliveries
    /\ orbitAsBuilt_orbitProtocol_signalRelays'
      := orbitAsBuilt_orbitProtocol_signalRelays
    /\ orbitAsBuilt_orbitProtocol_pushEvents'
      := orbitAsBuilt_orbitProtocol_pushEvents
    /\ orbitAsBuilt_orbitProtocol_act'
      := [kind |-> "politeReceiveOffer",
        actor |-> orbitAsBuilt_orbitProtocol_b_2147,
        target |-> orbitAsBuilt_orbitProtocol_a_2147,
        detail |->
          IF orbitAsBuilt_orbitProtocol_canApplyNow THEN "applied" ELSE "queued"]

(*
  @type: ((Str, Str) => Bool);
*)
orbitAsBuilt_orbitProtocol_politeDrainPendingOffer(orbitAsBuilt_orbitProtocol_b_2325,
orbitAsBuilt_orbitProtocol_a_2325) ==
  LET (*
    @type: (() => { avatarDirty: Bool, backgrounded: Bool, connEpoch: Int, knownPeers: Set(Str), localZone: Str, pushSubscribed: Bool, rtcReady: Bool, sock: Int, wsStatus: Str });
  *)
  orbitAsBuilt_orbitProtocol_cb ==
    orbitAsBuilt_orbitProtocol_clients[orbitAsBuilt_orbitProtocol_b_2325]
  IN
  LET (*
    @type: (() => { offerEpoch: Int, pendingOfferEpoch: Int, state: Str });
  *)
  orbitAsBuilt_orbitProtocol_mb ==
    orbitAsBuilt_orbitProtocol_media[
      <<orbitAsBuilt_orbitProtocol_b_2325, orbitAsBuilt_orbitProtocol_a_2325>>
    ]
  IN
  LET (*
    @type: (() => { offerEpoch: Int, pendingOfferEpoch: Int, state: Str });
  *)
  orbitAsBuilt_orbitProtocol_ma ==
    orbitAsBuilt_orbitProtocol_media[
      <<orbitAsBuilt_orbitProtocol_a_2325, orbitAsBuilt_orbitProtocol_b_2325>>
    ]
  IN
  LET (*
    @type: (() => Str);
  *)
  orbitAsBuilt_orbitProtocol_srvZa ==
    orbitAsBuilt_orbitProtocol_serverZoneOf(orbitAsBuilt_orbitProtocol_a_2325)
  IN
  LET (*
    @type: (() => Int);
  *)
  orbitAsBuilt_orbitProtocol_ep ==
    (orbitAsBuilt_orbitProtocol_mb)["pendingOfferEpoch"]
  IN
  LET (*
    @type: (() => Bool);
  *)
  orbitAsBuilt_orbitProtocol_isStale ==
    orbitAsBuilt_orbitProtocol_ep
      < orbitAsBuilt_orbitProtocol_clients[orbitAsBuilt_orbitProtocol_a_2325][
        "connEpoch"
      ]
  IN
  orbitAsBuilt_orbitProtocol_a_2325 /= orbitAsBuilt_orbitProtocol_b_2325
    /\ ~(orbitAsBuilt_orbitProtocol_isInitiator(orbitAsBuilt_orbitProtocol_b_2325,
    orbitAsBuilt_orbitProtocol_a_2325))
    /\ (orbitAsBuilt_orbitProtocol_cb)["wsStatus"] = "live"
    /\ (orbitAsBuilt_orbitProtocol_cb)["rtcReady"]
    /\ orbitAsBuilt_orbitProtocol_a_2325
      \in (orbitAsBuilt_orbitProtocol_cb)["knownPeers"]
    /\ orbitAsBuilt_orbitProtocol_canHear((orbitAsBuilt_orbitProtocol_cb)[
      "localZone"
    ], (orbitAsBuilt_orbitProtocol_srvZa))
    /\ orbitAsBuilt_orbitProtocol_ep > 0
    /\ (IF orbitAsBuilt_orbitProtocol_hasFix("clearPendingOnLeave")
      /\ orbitAsBuilt_orbitProtocol_isStale
    THEN orbitAsBuilt_orbitProtocol_media'
        := (LET (*
          @type: (() => (<<Str, Str>> -> { offerEpoch: Int, pendingOfferEpoch: Int, state: Str }));
        *)
        __quint_var45 == orbitAsBuilt_orbitProtocol_media
        IN
        LET (*
          @type: (() => Set(<<Str, Str>>));
        *)
        __quint_var46 == DOMAIN __quint_var45
        IN
        [
          __quint_var47 \in
            {<<
              orbitAsBuilt_orbitProtocol_b_2325, orbitAsBuilt_orbitProtocol_a_2325
            >>}
              \union __quint_var46 |->
            IF __quint_var47
              = <<
                orbitAsBuilt_orbitProtocol_b_2325, orbitAsBuilt_orbitProtocol_a_2325
              >>
            THEN [
              (orbitAsBuilt_orbitProtocol_mb) EXCEPT
                !["pendingOfferEpoch"] = 0
            ]
            ELSE (__quint_var45)[__quint_var47]
        ])
      /\ orbitAsBuilt_orbitProtocol_staleOfferApplied'
        := orbitAsBuilt_orbitProtocol_staleOfferApplied
    ELSE orbitAsBuilt_orbitProtocol_media'
        := (LET (*
          @type: (() => (<<Str, Str>> -> { offerEpoch: Int, pendingOfferEpoch: Int, state: Str }));
        *)
        __quint_var51 ==
          LET (*
            @type: (() => (<<Str, Str>> -> { offerEpoch: Int, pendingOfferEpoch: Int, state: Str }));
          *)
          __quint_var48 == orbitAsBuilt_orbitProtocol_media
          IN
          LET (*
            @type: (() => Set(<<Str, Str>>));
          *)
          __quint_var49 == DOMAIN __quint_var48
          IN
          [
            __quint_var50 \in
              {<<
                orbitAsBuilt_orbitProtocol_b_2325, orbitAsBuilt_orbitProtocol_a_2325
              >>}
                \union __quint_var49 |->
              IF __quint_var50
                = <<
                  orbitAsBuilt_orbitProtocol_b_2325, orbitAsBuilt_orbitProtocol_a_2325
                >>
              THEN [state |-> "connected",
                offerEpoch |-> orbitAsBuilt_orbitProtocol_ep,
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
              orbitAsBuilt_orbitProtocol_a_2325, orbitAsBuilt_orbitProtocol_b_2325
            >>}
              \union __quint_var52 |->
            IF __quint_var53
              = <<
                orbitAsBuilt_orbitProtocol_a_2325, orbitAsBuilt_orbitProtocol_b_2325
              >>
            THEN IF (orbitAsBuilt_orbitProtocol_ma)["state"] = "offer_sent"
              /\ (orbitAsBuilt_orbitProtocol_ma)["offerEpoch"]
                = orbitAsBuilt_orbitProtocol_ep
            THEN [
              (orbitAsBuilt_orbitProtocol_ma) EXCEPT
                !["state"] = "connected"
            ]
            ELSE orbitAsBuilt_orbitProtocol_ma
            ELSE (__quint_var51)[__quint_var53]
        ])
      /\ orbitAsBuilt_orbitProtocol_staleOfferApplied'
        := (orbitAsBuilt_orbitProtocol_staleOfferApplied
          \/ orbitAsBuilt_orbitProtocol_isStale))
    /\ orbitAsBuilt_orbitProtocol_nextSock'
      := orbitAsBuilt_orbitProtocol_nextSock
    /\ orbitAsBuilt_orbitProtocol_nextEventId'
      := orbitAsBuilt_orbitProtocol_nextEventId
    /\ orbitAsBuilt_orbitProtocol_sessions'
      := orbitAsBuilt_orbitProtocol_sessions
    /\ orbitAsBuilt_orbitProtocol_peersById'
      := orbitAsBuilt_orbitProtocol_peersById
    /\ orbitAsBuilt_orbitProtocol_roomMessages'
      := orbitAsBuilt_orbitProtocol_roomMessages
    /\ orbitAsBuilt_orbitProtocol_hibernatedCount'
      := orbitAsBuilt_orbitProtocol_hibernatedCount
    /\ orbitAsBuilt_orbitProtocol_clients' := orbitAsBuilt_orbitProtocol_clients
    /\ orbitAsBuilt_orbitProtocol_wireOffers'
      := orbitAsBuilt_orbitProtocol_wireOffers
    /\ orbitAsBuilt_orbitProtocol_nearbyDeliveries'
      := orbitAsBuilt_orbitProtocol_nearbyDeliveries
    /\ orbitAsBuilt_orbitProtocol_signalRelays'
      := orbitAsBuilt_orbitProtocol_signalRelays
    /\ orbitAsBuilt_orbitProtocol_pushEvents'
      := orbitAsBuilt_orbitProtocol_pushEvents
    /\ orbitAsBuilt_orbitProtocol_act'
      := [kind |-> "politeDrainPendingOffer",
        actor |-> orbitAsBuilt_orbitProtocol_b_2325,
        target |-> orbitAsBuilt_orbitProtocol_a_2325,
        detail |-> "drain"]

(*
  @type: (() => Bool);
*)
orbitAsBuilt_orbitProtocol_allSafety ==
  (((((orbitAsBuilt_orbitProtocol_roomSessionBijection
              /\ orbitAsBuilt_orbitProtocol_noNearbyChatAcousticLeak)
            /\ orbitAsBuilt_orbitProtocol_noCrossZoneWebRtcSignal)
          /\ orbitAsBuilt_orbitProtocol_noSpuriousReconnectPush)
        /\ orbitAsBuilt_orbitProtocol_noDoubleDesktopNotification)
      /\ orbitAsBuilt_orbitProtocol_noStaleOfferReplay)
    /\ orbitAsBuilt_orbitProtocol_noPermanentMediaWedge

(*
  @type: (() => Bool);
*)
orbitAsBuilt_orbitProtocol_step ==
  \E orbitAsBuilt_orbitProtocol_p \in orbitAsBuilt_orbitProtocol_PEERS:
    \E orbitAsBuilt_orbitProtocol_q \in orbitAsBuilt_orbitProtocol_PEERS:
      \E orbitAsBuilt_orbitProtocol_z \in orbitAsBuilt_orbitProtocol_ZONES:
        orbitAsBuilt_orbitProtocol_connectAndHello(orbitAsBuilt_orbitProtocol_p)
          \/ orbitAsBuilt_orbitProtocol_clientSocketDrop(orbitAsBuilt_orbitProtocol_p)
          \/ (Cardinality((DOMAIN orbitAsBuilt_orbitProtocol_sessions)) > 0
            /\ (\E orbitAsBuilt_orbitProtocol_s \in DOMAIN orbitAsBuilt_orbitProtocol_sessions:
              orbitAsBuilt_orbitProtocol_serverDropSocket(orbitAsBuilt_orbitProtocol_s)))
          \/ orbitAsBuilt_orbitProtocol_doHibernate
          \/ orbitAsBuilt_orbitProtocol_moveLocal(orbitAsBuilt_orbitProtocol_p, orbitAsBuilt_orbitProtocol_z)
          \/ orbitAsBuilt_orbitProtocol_flushAvatarUpdate(orbitAsBuilt_orbitProtocol_p)
          \/ orbitAsBuilt_orbitProtocol_finishRtcConfig(orbitAsBuilt_orbitProtocol_p)
          \/ orbitAsBuilt_orbitProtocol_toggleBackground(orbitAsBuilt_orbitProtocol_p)
          \/ orbitAsBuilt_orbitProtocol_sendNearbyChat(orbitAsBuilt_orbitProtocol_p)
          \/ orbitAsBuilt_orbitProtocol_sendRoomChat(orbitAsBuilt_orbitProtocol_p)
          \/ orbitAsBuilt_orbitProtocol_initiatorSendOffer(orbitAsBuilt_orbitProtocol_p,
          orbitAsBuilt_orbitProtocol_q)
          \/ (Cardinality(orbitAsBuilt_orbitProtocol_wireOffers) > 0
            /\ (\E orbitAsBuilt_orbitProtocol_o \in orbitAsBuilt_orbitProtocol_wireOffers:
              orbitAsBuilt_orbitProtocol_politeReceiveOffer(orbitAsBuilt_orbitProtocol_o[
                "toPeer"
              ], orbitAsBuilt_orbitProtocol_o["fromPeer"], orbitAsBuilt_orbitProtocol_o[
                "epoch"
              ])))
          \/ orbitAsBuilt_orbitProtocol_politeDrainPendingOffer(orbitAsBuilt_orbitProtocol_p,
          orbitAsBuilt_orbitProtocol_q)
          \/ orbitAsBuilt_orbitProtocol_mediaApplyError(orbitAsBuilt_orbitProtocol_p,
          orbitAsBuilt_orbitProtocol_q)

(*
  @type: (() => Bool);
*)
q_inv ==
  (orbitAsBuilt_orbitProtocol_allSafety /\ orbitAsBuilt_orbitProtocol_allSafety)

(*
  @type: (() => Bool);
*)
q_step == orbitAsBuilt_orbitProtocol_step

================================================================================
