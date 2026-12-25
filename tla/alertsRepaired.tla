---------------------------- MODULE alertsRepaired ----------------------------

EXTENDS Integers, Sequences, FiniteSets, TLC, Apalache, Variants

VARIABLE
  (*
    @type: Int;
  *)
  alertsRepaired_alertsProtocol_nextEventId

VARIABLE
  (*
    @type: (Str -> { inRoom: Bool, pushSubscribed: Bool, tab: Str });
  *)
  alertsRepaired_alertsProtocol_users

(*
  @type: (() => Set(Str));
*)
alertsRepaired_alertsProtocol_USERS == { "alice", "bob" }

(*
  @type: (() => { inRoom: Bool, pushSubscribed: Bool, tab: Str });
*)
alertsRepaired_alertsProtocol_initUser ==
  [inRoom |-> FALSE, tab |-> "closed", pushSubscribed |-> TRUE]

VARIABLE
  (*
    @type: Set({ actor: Str, eventId: Int, kind: Str, tag: Str, target: Str, wasReconnect: Bool });
  *)
  alertsRepaired_alertsProtocol_inFlightPush

VARIABLE
  (*
    @type: Set({ actor: Str, eventId: Int, kind: Str, source: Str, tag: Str, target: Str, wasReconnect: Bool });
  *)
  alertsRepaired_alertsProtocol_osTray

VARIABLE
  (*
    @type: Bool;
  *)
  alertsRepaired_alertsProtocol_shownWhileFocused

VARIABLE
  (*
    @type: Str;
  *)
  alertsRepaired_alertsProtocol_lastAction

(*
  @type: (() => Set(Str));
*)
alertsRepaired_alertsProtocol_FIXES == { "dedupTag", "silentTakeover" }

(*
  @type: ((Str, Int) => Str);
*)
alertsRepaired_alertsProtocol_sharedTag(alertsRepaired_alertsProtocol_kind_124, alertsRepaired_alertsProtocol_eid_124) ==
  IF alertsRepaired_alertsProtocol_kind_124 = "join"
  THEN IF alertsRepaired_alertsProtocol_eid_124 = 1
  THEN "join-e1"
  ELSE "join-e2"
  ELSE IF alertsRepaired_alertsProtocol_eid_124 = 1
  THEN "chat-e1"
  ELSE "chat-e2"

(*
  @type: (() => Int);
*)
alertsRepaired_alertsProtocol_MAX_EVENTS == 2

(*
  @type: ((Set({ actor: Str, eventId: Int, kind: Str, source: Str, tag: Str, target: Str, wasReconnect: Bool }), Set({ actor: Str, eventId: Int, kind: Str, source: Str, tag: Str, target: Str, wasReconnect: Bool })) => Set({ actor: Str, eventId: Int, kind: Str, source: Str, tag: Str, target: Str, wasReconnect: Bool }));
*)
alertsRepaired_alertsProtocol_upsertTray(alertsRepaired_alertsProtocol_tray_101,
alertsRepaired_alertsProtocol_incoming_101) ==
  LET (*
    @type: (() => Set({ actor: Str, eventId: Int, kind: Str, source: Str, tag: Str, target: Str, wasReconnect: Bool }));
  *)
  alertsRepaired_alertsProtocol_kept ==
    {
      alertsRepaired_alertsProtocol_old_94 \in
        alertsRepaired_alertsProtocol_tray_101:
        ~(\E alertsRepaired_alertsProtocol_n_91 \in alertsRepaired_alertsProtocol_incoming_101:
          alertsRepaired_alertsProtocol_n_91["target"]
              = alertsRepaired_alertsProtocol_old_94["target"]
            /\ alertsRepaired_alertsProtocol_n_91["tag"]
              = alertsRepaired_alertsProtocol_old_94["tag"])
    }
  IN
  alertsRepaired_alertsProtocol_kept
    \union alertsRepaired_alertsProtocol_incoming_101

(*
  @type: (() => Bool);
*)
alertsRepaired_alertsProtocol_init ==
  alertsRepaired_alertsProtocol_nextEventId = 1
    /\ alertsRepaired_alertsProtocol_users
      = [
        alertsRepaired_alertsProtocol___170 \in
          alertsRepaired_alertsProtocol_USERS |->
          alertsRepaired_alertsProtocol_initUser
      ]
    /\ alertsRepaired_alertsProtocol_inFlightPush = {}
    /\ alertsRepaired_alertsProtocol_osTray = {}
    /\ alertsRepaired_alertsProtocol_shownWhileFocused = FALSE
    /\ alertsRepaired_alertsProtocol_lastAction = "init"

(*
  @type: ((Str) => Bool);
*)
alertsRepaired_alertsProtocol_hasFix(alertsRepaired_alertsProtocol_name_15) ==
  alertsRepaired_alertsProtocol_name_15 \in alertsRepaired_alertsProtocol_FIXES

(*
  @type: ((Str, Str) => Bool);
*)
alertsRepaired_alertsProtocol_setTabFocus(alertsRepaired_alertsProtocol_u_710, alertsRepaired_alertsProtocol_nextTab_710) ==
  LET (*
    @type: (() => { inRoom: Bool, pushSubscribed: Bool, tab: Str });
  *)
  alertsRepaired_alertsProtocol_cur ==
    alertsRepaired_alertsProtocol_users[alertsRepaired_alertsProtocol_u_710]
  IN
  (alertsRepaired_alertsProtocol_cur)["inRoom"]
    /\ (alertsRepaired_alertsProtocol_cur)["tab"]
      /= alertsRepaired_alertsProtocol_nextTab_710
    /\ (alertsRepaired_alertsProtocol_nextTab_710 = "focused"
      \/ alertsRepaired_alertsProtocol_nextTab_710 = "background")
    /\ alertsRepaired_alertsProtocol_users'
      := (LET (*
        @type: (() => (Str -> { inRoom: Bool, pushSubscribed: Bool, tab: Str }));
      *)
      __quint_var3 == alertsRepaired_alertsProtocol_users
      IN
      LET (*@type: (() => Set(Str)); *) __quint_var4 == DOMAIN __quint_var3 IN
      [
        __quint_var5 \in
          {alertsRepaired_alertsProtocol_u_710} \union __quint_var4 |->
          IF __quint_var5 = alertsRepaired_alertsProtocol_u_710
          THEN [
            (alertsRepaired_alertsProtocol_cur) EXCEPT
              !["tab"] = alertsRepaired_alertsProtocol_nextTab_710
          ]
          ELSE (__quint_var3)[__quint_var5]
      ])
    /\ alertsRepaired_alertsProtocol_nextEventId'
      := alertsRepaired_alertsProtocol_nextEventId
    /\ alertsRepaired_alertsProtocol_inFlightPush'
      := alertsRepaired_alertsProtocol_inFlightPush
    /\ alertsRepaired_alertsProtocol_osTray'
      := alertsRepaired_alertsProtocol_osTray
    /\ alertsRepaired_alertsProtocol_shownWhileFocused'
      := alertsRepaired_alertsProtocol_shownWhileFocused
    /\ alertsRepaired_alertsProtocol_lastAction' := "setTabFocus"

(*
  @type: ((Str) => Bool);
*)
alertsRepaired_alertsProtocol_closeTab(alertsRepaired_alertsProtocol_u_751) ==
  LET (*
    @type: (() => { inRoom: Bool, pushSubscribed: Bool, tab: Str });
  *)
  alertsRepaired_alertsProtocol_cur ==
    alertsRepaired_alertsProtocol_users[alertsRepaired_alertsProtocol_u_751]
  IN
  (alertsRepaired_alertsProtocol_cur)["inRoom"]
    /\ alertsRepaired_alertsProtocol_users'
      := (LET (*
        @type: (() => (Str -> { inRoom: Bool, pushSubscribed: Bool, tab: Str }));
      *)
      __quint_var6 == alertsRepaired_alertsProtocol_users
      IN
      LET (*@type: (() => Set(Str)); *) __quint_var7 == DOMAIN __quint_var6 IN
      [
        __quint_var8 \in
          {alertsRepaired_alertsProtocol_u_751} \union __quint_var7 |->
          IF __quint_var8 = alertsRepaired_alertsProtocol_u_751
          THEN [
            [ (alertsRepaired_alertsProtocol_cur) EXCEPT !["inRoom"] = FALSE ] EXCEPT
              !["tab"] = "closed"
          ]
          ELSE (__quint_var6)[__quint_var8]
      ])
    /\ alertsRepaired_alertsProtocol_nextEventId'
      := alertsRepaired_alertsProtocol_nextEventId
    /\ alertsRepaired_alertsProtocol_inFlightPush'
      := alertsRepaired_alertsProtocol_inFlightPush
    /\ alertsRepaired_alertsProtocol_osTray'
      := alertsRepaired_alertsProtocol_osTray
    /\ alertsRepaired_alertsProtocol_shownWhileFocused'
      := alertsRepaired_alertsProtocol_shownWhileFocused
    /\ alertsRepaired_alertsProtocol_lastAction' := "closeTab"

(*
  @type: ((Str) => Bool);
*)
alertsRepaired_alertsProtocol_togglePushSub(alertsRepaired_alertsProtocol_u_789) ==
  LET (*
    @type: (() => { inRoom: Bool, pushSubscribed: Bool, tab: Str });
  *)
  alertsRepaired_alertsProtocol_cur ==
    alertsRepaired_alertsProtocol_users[alertsRepaired_alertsProtocol_u_789]
  IN
  alertsRepaired_alertsProtocol_users'
      := (LET (*
        @type: (() => (Str -> { inRoom: Bool, pushSubscribed: Bool, tab: Str }));
      *)
      __quint_var9 == alertsRepaired_alertsProtocol_users
      IN
      LET (*@type: (() => Set(Str)); *) __quint_var10 == DOMAIN __quint_var9 IN
      [
        __quint_var11 \in
          {alertsRepaired_alertsProtocol_u_789} \union __quint_var10 |->
          IF __quint_var11 = alertsRepaired_alertsProtocol_u_789
          THEN [
            (alertsRepaired_alertsProtocol_cur) EXCEPT
              !["pushSubscribed"] =
                ~((alertsRepaired_alertsProtocol_cur)["pushSubscribed"])
          ]
          ELSE (__quint_var9)[__quint_var11]
      ])
    /\ alertsRepaired_alertsProtocol_nextEventId'
      := alertsRepaired_alertsProtocol_nextEventId
    /\ alertsRepaired_alertsProtocol_inFlightPush'
      := alertsRepaired_alertsProtocol_inFlightPush
    /\ alertsRepaired_alertsProtocol_osTray'
      := alertsRepaired_alertsProtocol_osTray
    /\ alertsRepaired_alertsProtocol_shownWhileFocused'
      := alertsRepaired_alertsProtocol_shownWhileFocused
    /\ alertsRepaired_alertsProtocol_lastAction' := "togglePushSub"

(*
  @type: (({ actor: Str, eventId: Int, kind: Str, tag: Str, target: Str, wasReconnect: Bool }) => Bool);
*)
alertsRepaired_alertsProtocol_swReceivePush(alertsRepaired_alertsProtocol_pkt_658) ==
  LET (*
    @type: (() => { inRoom: Bool, pushSubscribed: Bool, tab: Str });
  *)
  alertsRepaired_alertsProtocol_targetUser ==
    alertsRepaired_alertsProtocol_users[
      alertsRepaired_alertsProtocol_pkt_658["target"]
    ]
  IN
  LET (*
    @type: (() => Bool);
  *)
  alertsRepaired_alertsProtocol_viewingSameRoom ==
    (alertsRepaired_alertsProtocol_targetUser)["tab"] = "focused"
  IN
  LET (*
    @type: (() => Set({ actor: Str, eventId: Int, kind: Str, source: Str, tag: Str, target: Str, wasReconnect: Bool }));
  *)
  alertsRepaired_alertsProtocol_nextNotifs ==
    IF alertsRepaired_alertsProtocol_viewingSameRoom
    THEN {}
    ELSE {[target |-> alertsRepaired_alertsProtocol_pkt_658["target"],
      tag |-> alertsRepaired_alertsProtocol_pkt_658["tag"],
      eventId |-> alertsRepaired_alertsProtocol_pkt_658["eventId"],
      actor |-> alertsRepaired_alertsProtocol_pkt_658["actor"],
      kind |-> alertsRepaired_alertsProtocol_pkt_658["kind"],
      source |-> "webpush",
      wasReconnect |-> alertsRepaired_alertsProtocol_pkt_658["wasReconnect"]]}
  IN
  alertsRepaired_alertsProtocol_pkt_658
      \in alertsRepaired_alertsProtocol_inFlightPush
    /\ alertsRepaired_alertsProtocol_inFlightPush'
      := alertsRepaired_alertsProtocol_inFlightPush
        \ {alertsRepaired_alertsProtocol_pkt_658}
    /\ alertsRepaired_alertsProtocol_osTray'
      := alertsRepaired_alertsProtocol_upsertTray(alertsRepaired_alertsProtocol_osTray,
      (alertsRepaired_alertsProtocol_nextNotifs))
    /\ alertsRepaired_alertsProtocol_shownWhileFocused'
      := (alertsRepaired_alertsProtocol_shownWhileFocused
        \/ (alertsRepaired_alertsProtocol_viewingSameRoom
          /\ Cardinality((alertsRepaired_alertsProtocol_nextNotifs)) > 0))
    /\ alertsRepaired_alertsProtocol_nextEventId'
      := alertsRepaired_alertsProtocol_nextEventId
    /\ alertsRepaired_alertsProtocol_users'
      := alertsRepaired_alertsProtocol_users
    /\ alertsRepaired_alertsProtocol_lastAction' := "swReceivePush"

(*
  @type: (() => Bool);
*)
alertsRepaired_alertsProtocol_noDuplicateAlert ==
  \A alertsRepaired_alertsProtocol_n1_854 \in alertsRepaired_alertsProtocol_osTray:
    \A alertsRepaired_alertsProtocol_n2_852 \in alertsRepaired_alertsProtocol_osTray:
      alertsRepaired_alertsProtocol_n1_854["target"]
          = alertsRepaired_alertsProtocol_n2_852["target"]
        /\ alertsRepaired_alertsProtocol_n1_854["eventId"]
          = alertsRepaired_alertsProtocol_n2_852["eventId"]
        => alertsRepaired_alertsProtocol_n1_854["tag"]
          = alertsRepaired_alertsProtocol_n2_852["tag"]

(*
  @type: (() => Bool);
*)
alertsRepaired_alertsProtocol_noSpuriousReconnectAlert ==
  (\A alertsRepaired_alertsProtocol_n_864 \in alertsRepaired_alertsProtocol_osTray:
      ~(alertsRepaired_alertsProtocol_n_864["wasReconnect"]))
    /\ (\A alertsRepaired_alertsProtocol_p_872 \in alertsRepaired_alertsProtocol_inFlightPush:
      ~(alertsRepaired_alertsProtocol_p_872["wasReconnect"]))

(*
  @type: (() => Bool);
*)
alertsRepaired_alertsProtocol_noSelfAlert ==
  (\A alertsRepaired_alertsProtocol_n_886 \in alertsRepaired_alertsProtocol_osTray:
      alertsRepaired_alertsProtocol_n_886["actor"]
        /= alertsRepaired_alertsProtocol_n_886["target"])
    /\ (\A alertsRepaired_alertsProtocol_p_897 \in alertsRepaired_alertsProtocol_inFlightPush:
      alertsRepaired_alertsProtocol_p_897["actor"]
        /= alertsRepaired_alertsProtocol_p_897["target"])

(*
  @type: (() => Bool);
*)
alertsRepaired_alertsProtocol_noAlertWhileFocused ==
  ~alertsRepaired_alertsProtocol_shownWhileFocused

(*
  @type: (() => Bool);
*)
q_init == alertsRepaired_alertsProtocol_init

(*
  @type: ((Str, Int) => Str);
*)
alertsRepaired_alertsProtocol_serverTag(alertsRepaired_alertsProtocol_kind_143, alertsRepaired_alertsProtocol_eid_143) ==
  IF alertsRepaired_alertsProtocol_hasFix("dedupTag")
  THEN alertsRepaired_alertsProtocol_sharedTag(alertsRepaired_alertsProtocol_kind_143,
  alertsRepaired_alertsProtocol_eid_143)
  ELSE IF alertsRepaired_alertsProtocol_kind_143 = "join"
  THEN "join-server-ts"
  ELSE "chat-server-ts"

(*
  @type: ((Str, Int) => Str);
*)
alertsRepaired_alertsProtocol_clientTag(alertsRepaired_alertsProtocol_kind_162, alertsRepaired_alertsProtocol_eid_162) ==
  IF alertsRepaired_alertsProtocol_hasFix("dedupTag")
  THEN alertsRepaired_alertsProtocol_sharedTag(alertsRepaired_alertsProtocol_kind_162,
  alertsRepaired_alertsProtocol_eid_162)
  ELSE IF alertsRepaired_alertsProtocol_kind_162 = "join"
  THEN "join-client-ts"
  ELSE "chat-client-ts"

(*
  @type: (() => Bool);
*)
alertsRepaired_alertsProtocol_allAlertSafety ==
  ((alertsRepaired_alertsProtocol_noDuplicateAlert
        /\ alertsRepaired_alertsProtocol_noSpuriousReconnectAlert)
      /\ alertsRepaired_alertsProtocol_noSelfAlert)
    /\ alertsRepaired_alertsProtocol_noAlertWhileFocused

(*
  @type: ((Str) => Bool);
*)
alertsRepaired_alertsProtocol_joinRoom(alertsRepaired_alertsProtocol_actor_316) ==
  LET (*
    @type: (() => { inRoom: Bool, pushSubscribed: Bool, tab: Str });
  *)
  alertsRepaired_alertsProtocol_u ==
    alertsRepaired_alertsProtocol_users[alertsRepaired_alertsProtocol_actor_316]
  IN
  LET (*
    @type: (() => Int);
  *)
  alertsRepaired_alertsProtocol_eid == alertsRepaired_alertsProtocol_nextEventId
  IN
  LET (*
    @type: (() => Set({ actor: Str, eventId: Int, kind: Str, tag: Str, target: Str, wasReconnect: Bool }));
  *)
  alertsRepaired_alertsProtocol_pushes ==
    {
      ([eventId |-> alertsRepaired_alertsProtocol_eid,
        actor |-> alertsRepaired_alertsProtocol_actor_316,
        target |-> alertsRepaired_alertsProtocol_t_226,
        kind |-> "join",
        tag |->
          alertsRepaired_alertsProtocol_serverTag("join", (alertsRepaired_alertsProtocol_eid)),
        wasReconnect |-> FALSE]):
        alertsRepaired_alertsProtocol_t_226 \in
          {
            alertsRepaired_alertsProtocol_t_208 \in
              alertsRepaired_alertsProtocol_USERS:
              alertsRepaired_alertsProtocol_t_208
                  /= alertsRepaired_alertsProtocol_actor_316
                /\ alertsRepaired_alertsProtocol_users[
                  alertsRepaired_alertsProtocol_t_208
                ][
                  "pushSubscribed"
                ]
          }
    }
  IN
  LET (*
    @type: (() => Set({ actor: Str, eventId: Int, kind: Str, source: Str, tag: Str, target: Str, wasReconnect: Bool }));
  *)
  alertsRepaired_alertsProtocol_localNotifs ==
    {
      ([target |-> alertsRepaired_alertsProtocol_t_268,
        tag |->
          alertsRepaired_alertsProtocol_clientTag("join", (alertsRepaired_alertsProtocol_eid)),
        eventId |-> alertsRepaired_alertsProtocol_eid,
        actor |-> alertsRepaired_alertsProtocol_actor_316,
        kind |-> "join",
        source |-> "local",
        wasReconnect |-> FALSE]):
        alertsRepaired_alertsProtocol_t_268 \in
          {
            alertsRepaired_alertsProtocol_t_248 \in
              alertsRepaired_alertsProtocol_USERS:
              (alertsRepaired_alertsProtocol_t_248
                    /= alertsRepaired_alertsProtocol_actor_316
                  /\ alertsRepaired_alertsProtocol_users[
                    alertsRepaired_alertsProtocol_t_248
                  ][
                    "inRoom"
                  ])
                /\ alertsRepaired_alertsProtocol_users[
                  alertsRepaired_alertsProtocol_t_248
                ][
                  "tab"
                ]
                  = "background"
          }
    }
  IN
  ~((alertsRepaired_alertsProtocol_u)["inRoom"])
    /\ alertsRepaired_alertsProtocol_nextEventId
      <= alertsRepaired_alertsProtocol_MAX_EVENTS
    /\ alertsRepaired_alertsProtocol_nextEventId'
      := alertsRepaired_alertsProtocol_nextEventId + 1
    /\ alertsRepaired_alertsProtocol_users'
      := (LET (*
        @type: (() => (Str -> { inRoom: Bool, pushSubscribed: Bool, tab: Str }));
      *)
      __quint_var0 == alertsRepaired_alertsProtocol_users
      IN
      LET (*@type: (() => Set(Str)); *) __quint_var1 == DOMAIN __quint_var0 IN
      [
        __quint_var2 \in
          {alertsRepaired_alertsProtocol_actor_316} \union __quint_var1 |->
          IF __quint_var2 = alertsRepaired_alertsProtocol_actor_316
          THEN [
            [ (alertsRepaired_alertsProtocol_u) EXCEPT !["inRoom"] = TRUE ] EXCEPT
              !["tab"] = "focused"
          ]
          ELSE (__quint_var0)[__quint_var2]
      ])
    /\ alertsRepaired_alertsProtocol_inFlightPush'
      := alertsRepaired_alertsProtocol_inFlightPush
        \union alertsRepaired_alertsProtocol_pushes
    /\ alertsRepaired_alertsProtocol_osTray'
      := alertsRepaired_alertsProtocol_upsertTray(alertsRepaired_alertsProtocol_osTray,
      (alertsRepaired_alertsProtocol_localNotifs))
    /\ alertsRepaired_alertsProtocol_shownWhileFocused'
      := alertsRepaired_alertsProtocol_shownWhileFocused
    /\ alertsRepaired_alertsProtocol_lastAction' := "joinRoom"

(*
  @type: ((Str) => Bool);
*)
alertsRepaired_alertsProtocol_reconnectTakeover(alertsRepaired_alertsProtocol_actor_447) ==
  LET (*
    @type: (() => { inRoom: Bool, pushSubscribed: Bool, tab: Str });
  *)
  alertsRepaired_alertsProtocol_u ==
    alertsRepaired_alertsProtocol_users[alertsRepaired_alertsProtocol_actor_447]
  IN
  LET (*
    @type: (() => Int);
  *)
  alertsRepaired_alertsProtocol_eid == alertsRepaired_alertsProtocol_nextEventId
  IN
  LET (*
    @type: (() => Bool);
  *)
  alertsRepaired_alertsProtocol_emit ==
    ~(alertsRepaired_alertsProtocol_hasFix("silentTakeover"))
  IN
  LET (*
    @type: (() => Set({ actor: Str, eventId: Int, kind: Str, tag: Str, target: Str, wasReconnect: Bool }));
  *)
  alertsRepaired_alertsProtocol_pushes ==
    IF alertsRepaired_alertsProtocol_emit
    THEN {
      ([eventId |-> alertsRepaired_alertsProtocol_eid,
        actor |-> alertsRepaired_alertsProtocol_actor_447,
        target |-> alertsRepaired_alertsProtocol_t_361,
        kind |-> "join",
        tag |->
          alertsRepaired_alertsProtocol_serverTag("join", (alertsRepaired_alertsProtocol_eid)),
        wasReconnect |-> TRUE]):
        alertsRepaired_alertsProtocol_t_361 \in
          {
            alertsRepaired_alertsProtocol_t_343 \in
              alertsRepaired_alertsProtocol_USERS:
              alertsRepaired_alertsProtocol_t_343
                  /= alertsRepaired_alertsProtocol_actor_447
                /\ alertsRepaired_alertsProtocol_users[
                  alertsRepaired_alertsProtocol_t_343
                ][
                  "pushSubscribed"
                ]
          }
    }
    ELSE {}
  IN
  LET (*
    @type: (() => Set({ actor: Str, eventId: Int, kind: Str, source: Str, tag: Str, target: Str, wasReconnect: Bool }));
  *)
  alertsRepaired_alertsProtocol_localNotifs ==
    IF alertsRepaired_alertsProtocol_emit
    THEN {
      ([target |-> alertsRepaired_alertsProtocol_t_406,
        tag |->
          alertsRepaired_alertsProtocol_clientTag("join", (alertsRepaired_alertsProtocol_eid)),
        eventId |-> alertsRepaired_alertsProtocol_eid,
        actor |-> alertsRepaired_alertsProtocol_actor_447,
        kind |-> "join",
        source |-> "local",
        wasReconnect |-> TRUE]):
        alertsRepaired_alertsProtocol_t_406 \in
          {
            alertsRepaired_alertsProtocol_t_386 \in
              alertsRepaired_alertsProtocol_USERS:
              (alertsRepaired_alertsProtocol_t_386
                    /= alertsRepaired_alertsProtocol_actor_447
                  /\ alertsRepaired_alertsProtocol_users[
                    alertsRepaired_alertsProtocol_t_386
                  ][
                    "inRoom"
                  ])
                /\ alertsRepaired_alertsProtocol_users[
                  alertsRepaired_alertsProtocol_t_386
                ][
                  "tab"
                ]
                  = "background"
          }
    }
    ELSE {}
  IN
  (alertsRepaired_alertsProtocol_u)["inRoom"]
    /\ alertsRepaired_alertsProtocol_nextEventId
      <= alertsRepaired_alertsProtocol_MAX_EVENTS
    /\ alertsRepaired_alertsProtocol_nextEventId'
      := alertsRepaired_alertsProtocol_nextEventId + 1
    /\ alertsRepaired_alertsProtocol_users'
      := alertsRepaired_alertsProtocol_users
    /\ alertsRepaired_alertsProtocol_inFlightPush'
      := alertsRepaired_alertsProtocol_inFlightPush
        \union alertsRepaired_alertsProtocol_pushes
    /\ alertsRepaired_alertsProtocol_osTray'
      := alertsRepaired_alertsProtocol_upsertTray(alertsRepaired_alertsProtocol_osTray,
      (alertsRepaired_alertsProtocol_localNotifs))
    /\ alertsRepaired_alertsProtocol_shownWhileFocused'
      := alertsRepaired_alertsProtocol_shownWhileFocused
    /\ alertsRepaired_alertsProtocol_lastAction' := "reconnectTakeover"

(*
  @type: ((Str) => Bool);
*)
alertsRepaired_alertsProtocol_sendRoomChat(alertsRepaired_alertsProtocol_actor_572) ==
  LET (*
    @type: (() => { inRoom: Bool, pushSubscribed: Bool, tab: Str });
  *)
  alertsRepaired_alertsProtocol_u ==
    alertsRepaired_alertsProtocol_users[alertsRepaired_alertsProtocol_actor_572]
  IN
  LET (*
    @type: (() => Int);
  *)
  alertsRepaired_alertsProtocol_eid == alertsRepaired_alertsProtocol_nextEventId
  IN
  LET (*
    @type: (() => Set({ actor: Str, eventId: Int, kind: Str, tag: Str, target: Str, wasReconnect: Bool }));
  *)
  alertsRepaired_alertsProtocol_pushes ==
    {
      ([eventId |-> alertsRepaired_alertsProtocol_eid,
        actor |-> alertsRepaired_alertsProtocol_actor_572,
        target |-> alertsRepaired_alertsProtocol_t_487,
        kind |-> "chat",
        tag |->
          alertsRepaired_alertsProtocol_serverTag("chat", (alertsRepaired_alertsProtocol_eid)),
        wasReconnect |-> FALSE]):
        alertsRepaired_alertsProtocol_t_487 \in
          {
            alertsRepaired_alertsProtocol_t_469 \in
              alertsRepaired_alertsProtocol_USERS:
              alertsRepaired_alertsProtocol_t_469
                  /= alertsRepaired_alertsProtocol_actor_572
                /\ alertsRepaired_alertsProtocol_users[
                  alertsRepaired_alertsProtocol_t_469
                ][
                  "pushSubscribed"
                ]
          }
    }
  IN
  LET (*
    @type: (() => Set({ actor: Str, eventId: Int, kind: Str, source: Str, tag: Str, target: Str, wasReconnect: Bool }));
  *)
  alertsRepaired_alertsProtocol_localNotifs ==
    {
      ([target |-> alertsRepaired_alertsProtocol_t_529,
        tag |->
          alertsRepaired_alertsProtocol_clientTag("chat", (alertsRepaired_alertsProtocol_eid)),
        eventId |-> alertsRepaired_alertsProtocol_eid,
        actor |-> alertsRepaired_alertsProtocol_actor_572,
        kind |-> "chat",
        source |-> "local",
        wasReconnect |-> FALSE]):
        alertsRepaired_alertsProtocol_t_529 \in
          {
            alertsRepaired_alertsProtocol_t_509 \in
              alertsRepaired_alertsProtocol_USERS:
              (alertsRepaired_alertsProtocol_t_509
                    /= alertsRepaired_alertsProtocol_actor_572
                  /\ alertsRepaired_alertsProtocol_users[
                    alertsRepaired_alertsProtocol_t_509
                  ][
                    "inRoom"
                  ])
                /\ alertsRepaired_alertsProtocol_users[
                  alertsRepaired_alertsProtocol_t_509
                ][
                  "tab"
                ]
                  = "background"
          }
    }
  IN
  (alertsRepaired_alertsProtocol_u)["inRoom"]
    /\ (alertsRepaired_alertsProtocol_u)["tab"] = "focused"
    /\ alertsRepaired_alertsProtocol_nextEventId
      <= alertsRepaired_alertsProtocol_MAX_EVENTS
    /\ alertsRepaired_alertsProtocol_nextEventId'
      := alertsRepaired_alertsProtocol_nextEventId + 1
    /\ alertsRepaired_alertsProtocol_users'
      := alertsRepaired_alertsProtocol_users
    /\ alertsRepaired_alertsProtocol_inFlightPush'
      := alertsRepaired_alertsProtocol_inFlightPush
        \union alertsRepaired_alertsProtocol_pushes
    /\ alertsRepaired_alertsProtocol_osTray'
      := alertsRepaired_alertsProtocol_upsertTray(alertsRepaired_alertsProtocol_osTray,
      (alertsRepaired_alertsProtocol_localNotifs))
    /\ alertsRepaired_alertsProtocol_shownWhileFocused'
      := alertsRepaired_alertsProtocol_shownWhileFocused
    /\ alertsRepaired_alertsProtocol_lastAction' := "sendRoomChat"

(*
  @type: (() => Bool);
*)
q_inv ==
  (alertsRepaired_alertsProtocol_allAlertSafety
      /\ alertsRepaired_alertsProtocol_allAlertSafety)

(*
  @type: (() => Bool);
*)
alertsRepaired_alertsProtocol_step ==
  \E alertsRepaired_alertsProtocol_u \in alertsRepaired_alertsProtocol_USERS:
    alertsRepaired_alertsProtocol_joinRoom(alertsRepaired_alertsProtocol_u)
      \/ alertsRepaired_alertsProtocol_reconnectTakeover(alertsRepaired_alertsProtocol_u)
      \/ alertsRepaired_alertsProtocol_sendRoomChat(alertsRepaired_alertsProtocol_u)
      \/ alertsRepaired_alertsProtocol_setTabFocus(alertsRepaired_alertsProtocol_u,
      "background")
      \/ alertsRepaired_alertsProtocol_setTabFocus(alertsRepaired_alertsProtocol_u,
      "focused")
      \/ alertsRepaired_alertsProtocol_closeTab(alertsRepaired_alertsProtocol_u)
      \/ alertsRepaired_alertsProtocol_togglePushSub(alertsRepaired_alertsProtocol_u)
      \/ (Cardinality(alertsRepaired_alertsProtocol_inFlightPush) > 0
        /\ (\E alertsRepaired_alertsProtocol_pkt \in alertsRepaired_alertsProtocol_inFlightPush:
          alertsRepaired_alertsProtocol_swReceivePush(alertsRepaired_alertsProtocol_pkt)))

(*
  @type: (() => Bool);
*)
q_step == alertsRepaired_alertsProtocol_step

================================================================================
