----------------------------- MODULE alertsAsBuilt -----------------------------

EXTENDS Integers, Sequences, FiniteSets, TLC, Apalache, Variants

VARIABLE
  (*
    @type: Int;
  *)
  alertsAsBuilt_alertsProtocol_nextEventId

VARIABLE
  (*
    @type: (Str -> { inRoom: Bool, pushSubscribed: Bool, tab: Str });
  *)
  alertsAsBuilt_alertsProtocol_users

(*
  @type: (() => Set(Str));
*)
alertsAsBuilt_alertsProtocol_USERS == { "alice", "bob" }

(*
  @type: (() => { inRoom: Bool, pushSubscribed: Bool, tab: Str });
*)
alertsAsBuilt_alertsProtocol_initUser ==
  [inRoom |-> FALSE, tab |-> "closed", pushSubscribed |-> TRUE]

VARIABLE
  (*
    @type: Set({ actor: Str, eventId: Int, kind: Str, tag: Str, target: Str, wasReconnect: Bool });
  *)
  alertsAsBuilt_alertsProtocol_inFlightPush

VARIABLE
  (*
    @type: Set({ actor: Str, eventId: Int, kind: Str, source: Str, tag: Str, target: Str, wasReconnect: Bool });
  *)
  alertsAsBuilt_alertsProtocol_osTray

VARIABLE
  (*
    @type: Bool;
  *)
  alertsAsBuilt_alertsProtocol_shownWhileFocused

VARIABLE
  (*
    @type: Str;
  *)
  alertsAsBuilt_alertsProtocol_lastAction

(*
  @type: (() => Set(Str));
*)
alertsAsBuilt_alertsProtocol_FIXES == {}

(*
  @type: ((Str, Int) => Str);
*)
alertsAsBuilt_alertsProtocol_sharedTag(alertsAsBuilt_alertsProtocol_kind_124, alertsAsBuilt_alertsProtocol_eid_124) ==
  IF alertsAsBuilt_alertsProtocol_kind_124 = "join"
  THEN IF alertsAsBuilt_alertsProtocol_eid_124 = 1 THEN "join-e1" ELSE "join-e2"
  ELSE IF alertsAsBuilt_alertsProtocol_eid_124 = 1 THEN "chat-e1" ELSE "chat-e2"

(*
  @type: (() => Int);
*)
alertsAsBuilt_alertsProtocol_MAX_EVENTS == 2

(*
  @type: ((Set({ actor: Str, eventId: Int, kind: Str, source: Str, tag: Str, target: Str, wasReconnect: Bool }), Set({ actor: Str, eventId: Int, kind: Str, source: Str, tag: Str, target: Str, wasReconnect: Bool })) => Set({ actor: Str, eventId: Int, kind: Str, source: Str, tag: Str, target: Str, wasReconnect: Bool }));
*)
alertsAsBuilt_alertsProtocol_upsertTray(alertsAsBuilt_alertsProtocol_tray_101, alertsAsBuilt_alertsProtocol_incoming_101) ==
  LET (*
    @type: (() => Set({ actor: Str, eventId: Int, kind: Str, source: Str, tag: Str, target: Str, wasReconnect: Bool }));
  *)
  alertsAsBuilt_alertsProtocol_kept ==
    {
      alertsAsBuilt_alertsProtocol_old_94 \in
        alertsAsBuilt_alertsProtocol_tray_101:
        ~(\E alertsAsBuilt_alertsProtocol_n_91 \in alertsAsBuilt_alertsProtocol_incoming_101:
          alertsAsBuilt_alertsProtocol_n_91["target"]
              = alertsAsBuilt_alertsProtocol_old_94["target"]
            /\ alertsAsBuilt_alertsProtocol_n_91["tag"]
              = alertsAsBuilt_alertsProtocol_old_94["tag"])
    }
  IN
  alertsAsBuilt_alertsProtocol_kept
    \union alertsAsBuilt_alertsProtocol_incoming_101

(*
  @type: (() => Bool);
*)
alertsAsBuilt_alertsProtocol_init ==
  alertsAsBuilt_alertsProtocol_nextEventId = 1
    /\ alertsAsBuilt_alertsProtocol_users
      = [
        alertsAsBuilt_alertsProtocol___170 \in
          alertsAsBuilt_alertsProtocol_USERS |->
          alertsAsBuilt_alertsProtocol_initUser
      ]
    /\ alertsAsBuilt_alertsProtocol_inFlightPush = {}
    /\ alertsAsBuilt_alertsProtocol_osTray = {}
    /\ alertsAsBuilt_alertsProtocol_shownWhileFocused = FALSE
    /\ alertsAsBuilt_alertsProtocol_lastAction = "init"

(*
  @type: ((Str) => Bool);
*)
alertsAsBuilt_alertsProtocol_hasFix(alertsAsBuilt_alertsProtocol_name_15) ==
  alertsAsBuilt_alertsProtocol_name_15 \in alertsAsBuilt_alertsProtocol_FIXES

(*
  @type: ((Str, Str) => Bool);
*)
alertsAsBuilt_alertsProtocol_setTabFocus(alertsAsBuilt_alertsProtocol_u_710, alertsAsBuilt_alertsProtocol_nextTab_710) ==
  LET (*
    @type: (() => { inRoom: Bool, pushSubscribed: Bool, tab: Str });
  *)
  alertsAsBuilt_alertsProtocol_cur ==
    alertsAsBuilt_alertsProtocol_users[alertsAsBuilt_alertsProtocol_u_710]
  IN
  (alertsAsBuilt_alertsProtocol_cur)["inRoom"]
    /\ (alertsAsBuilt_alertsProtocol_cur)["tab"]
      /= alertsAsBuilt_alertsProtocol_nextTab_710
    /\ (alertsAsBuilt_alertsProtocol_nextTab_710 = "focused"
      \/ alertsAsBuilt_alertsProtocol_nextTab_710 = "background")
    /\ alertsAsBuilt_alertsProtocol_users'
      := (LET (*
        @type: (() => (Str -> { inRoom: Bool, pushSubscribed: Bool, tab: Str }));
      *)
      __quint_var3 == alertsAsBuilt_alertsProtocol_users
      IN
      LET (*@type: (() => Set(Str)); *) __quint_var4 == DOMAIN __quint_var3 IN
      [
        __quint_var5 \in
          {alertsAsBuilt_alertsProtocol_u_710} \union __quint_var4 |->
          IF __quint_var5 = alertsAsBuilt_alertsProtocol_u_710
          THEN [
            (alertsAsBuilt_alertsProtocol_cur) EXCEPT
              !["tab"] = alertsAsBuilt_alertsProtocol_nextTab_710
          ]
          ELSE (__quint_var3)[__quint_var5]
      ])
    /\ alertsAsBuilt_alertsProtocol_nextEventId'
      := alertsAsBuilt_alertsProtocol_nextEventId
    /\ alertsAsBuilt_alertsProtocol_inFlightPush'
      := alertsAsBuilt_alertsProtocol_inFlightPush
    /\ alertsAsBuilt_alertsProtocol_osTray'
      := alertsAsBuilt_alertsProtocol_osTray
    /\ alertsAsBuilt_alertsProtocol_shownWhileFocused'
      := alertsAsBuilt_alertsProtocol_shownWhileFocused
    /\ alertsAsBuilt_alertsProtocol_lastAction' := "setTabFocus"

(*
  @type: ((Str) => Bool);
*)
alertsAsBuilt_alertsProtocol_closeTab(alertsAsBuilt_alertsProtocol_u_751) ==
  LET (*
    @type: (() => { inRoom: Bool, pushSubscribed: Bool, tab: Str });
  *)
  alertsAsBuilt_alertsProtocol_cur ==
    alertsAsBuilt_alertsProtocol_users[alertsAsBuilt_alertsProtocol_u_751]
  IN
  (alertsAsBuilt_alertsProtocol_cur)["inRoom"]
    /\ alertsAsBuilt_alertsProtocol_users'
      := (LET (*
        @type: (() => (Str -> { inRoom: Bool, pushSubscribed: Bool, tab: Str }));
      *)
      __quint_var6 == alertsAsBuilt_alertsProtocol_users
      IN
      LET (*@type: (() => Set(Str)); *) __quint_var7 == DOMAIN __quint_var6 IN
      [
        __quint_var8 \in
          {alertsAsBuilt_alertsProtocol_u_751} \union __quint_var7 |->
          IF __quint_var8 = alertsAsBuilt_alertsProtocol_u_751
          THEN [
            [ (alertsAsBuilt_alertsProtocol_cur) EXCEPT !["inRoom"] = FALSE ] EXCEPT
              !["tab"] = "closed"
          ]
          ELSE (__quint_var6)[__quint_var8]
      ])
    /\ alertsAsBuilt_alertsProtocol_nextEventId'
      := alertsAsBuilt_alertsProtocol_nextEventId
    /\ alertsAsBuilt_alertsProtocol_inFlightPush'
      := alertsAsBuilt_alertsProtocol_inFlightPush
    /\ alertsAsBuilt_alertsProtocol_osTray'
      := alertsAsBuilt_alertsProtocol_osTray
    /\ alertsAsBuilt_alertsProtocol_shownWhileFocused'
      := alertsAsBuilt_alertsProtocol_shownWhileFocused
    /\ alertsAsBuilt_alertsProtocol_lastAction' := "closeTab"

(*
  @type: ((Str) => Bool);
*)
alertsAsBuilt_alertsProtocol_togglePushSub(alertsAsBuilt_alertsProtocol_u_789) ==
  LET (*
    @type: (() => { inRoom: Bool, pushSubscribed: Bool, tab: Str });
  *)
  alertsAsBuilt_alertsProtocol_cur ==
    alertsAsBuilt_alertsProtocol_users[alertsAsBuilt_alertsProtocol_u_789]
  IN
  alertsAsBuilt_alertsProtocol_users'
      := (LET (*
        @type: (() => (Str -> { inRoom: Bool, pushSubscribed: Bool, tab: Str }));
      *)
      __quint_var9 == alertsAsBuilt_alertsProtocol_users
      IN
      LET (*@type: (() => Set(Str)); *) __quint_var10 == DOMAIN __quint_var9 IN
      [
        __quint_var11 \in
          {alertsAsBuilt_alertsProtocol_u_789} \union __quint_var10 |->
          IF __quint_var11 = alertsAsBuilt_alertsProtocol_u_789
          THEN [
            (alertsAsBuilt_alertsProtocol_cur) EXCEPT
              !["pushSubscribed"] =
                ~((alertsAsBuilt_alertsProtocol_cur)["pushSubscribed"])
          ]
          ELSE (__quint_var9)[__quint_var11]
      ])
    /\ alertsAsBuilt_alertsProtocol_nextEventId'
      := alertsAsBuilt_alertsProtocol_nextEventId
    /\ alertsAsBuilt_alertsProtocol_inFlightPush'
      := alertsAsBuilt_alertsProtocol_inFlightPush
    /\ alertsAsBuilt_alertsProtocol_osTray'
      := alertsAsBuilt_alertsProtocol_osTray
    /\ alertsAsBuilt_alertsProtocol_shownWhileFocused'
      := alertsAsBuilt_alertsProtocol_shownWhileFocused
    /\ alertsAsBuilt_alertsProtocol_lastAction' := "togglePushSub"

(*
  @type: (({ actor: Str, eventId: Int, kind: Str, tag: Str, target: Str, wasReconnect: Bool }) => Bool);
*)
alertsAsBuilt_alertsProtocol_swReceivePush(alertsAsBuilt_alertsProtocol_pkt_658) ==
  LET (*
    @type: (() => { inRoom: Bool, pushSubscribed: Bool, tab: Str });
  *)
  alertsAsBuilt_alertsProtocol_targetUser ==
    alertsAsBuilt_alertsProtocol_users[
      alertsAsBuilt_alertsProtocol_pkt_658["target"]
    ]
  IN
  LET (*
    @type: (() => Bool);
  *)
  alertsAsBuilt_alertsProtocol_viewingSameRoom ==
    (alertsAsBuilt_alertsProtocol_targetUser)["tab"] = "focused"
  IN
  LET (*
    @type: (() => Set({ actor: Str, eventId: Int, kind: Str, source: Str, tag: Str, target: Str, wasReconnect: Bool }));
  *)
  alertsAsBuilt_alertsProtocol_nextNotifs ==
    IF alertsAsBuilt_alertsProtocol_viewingSameRoom
    THEN {}
    ELSE {[target |-> alertsAsBuilt_alertsProtocol_pkt_658["target"],
      tag |-> alertsAsBuilt_alertsProtocol_pkt_658["tag"],
      eventId |-> alertsAsBuilt_alertsProtocol_pkt_658["eventId"],
      actor |-> alertsAsBuilt_alertsProtocol_pkt_658["actor"],
      kind |-> alertsAsBuilt_alertsProtocol_pkt_658["kind"],
      source |-> "webpush",
      wasReconnect |-> alertsAsBuilt_alertsProtocol_pkt_658["wasReconnect"]]}
  IN
  alertsAsBuilt_alertsProtocol_pkt_658
      \in alertsAsBuilt_alertsProtocol_inFlightPush
    /\ alertsAsBuilt_alertsProtocol_inFlightPush'
      := alertsAsBuilt_alertsProtocol_inFlightPush
        \ {alertsAsBuilt_alertsProtocol_pkt_658}
    /\ alertsAsBuilt_alertsProtocol_osTray'
      := alertsAsBuilt_alertsProtocol_upsertTray(alertsAsBuilt_alertsProtocol_osTray,
      (alertsAsBuilt_alertsProtocol_nextNotifs))
    /\ alertsAsBuilt_alertsProtocol_shownWhileFocused'
      := (alertsAsBuilt_alertsProtocol_shownWhileFocused
        \/ (alertsAsBuilt_alertsProtocol_viewingSameRoom
          /\ Cardinality((alertsAsBuilt_alertsProtocol_nextNotifs)) > 0))
    /\ alertsAsBuilt_alertsProtocol_nextEventId'
      := alertsAsBuilt_alertsProtocol_nextEventId
    /\ alertsAsBuilt_alertsProtocol_users' := alertsAsBuilt_alertsProtocol_users
    /\ alertsAsBuilt_alertsProtocol_lastAction' := "swReceivePush"

(*
  @type: (() => Bool);
*)
alertsAsBuilt_alertsProtocol_noDuplicateAlert ==
  \A alertsAsBuilt_alertsProtocol_n1_854 \in alertsAsBuilt_alertsProtocol_osTray:
    \A alertsAsBuilt_alertsProtocol_n2_852 \in alertsAsBuilt_alertsProtocol_osTray:
      alertsAsBuilt_alertsProtocol_n1_854["target"]
          = alertsAsBuilt_alertsProtocol_n2_852["target"]
        /\ alertsAsBuilt_alertsProtocol_n1_854["eventId"]
          = alertsAsBuilt_alertsProtocol_n2_852["eventId"]
        => alertsAsBuilt_alertsProtocol_n1_854["tag"]
          = alertsAsBuilt_alertsProtocol_n2_852["tag"]

(*
  @type: (() => Bool);
*)
alertsAsBuilt_alertsProtocol_noSpuriousReconnectAlert ==
  (\A alertsAsBuilt_alertsProtocol_n_864 \in alertsAsBuilt_alertsProtocol_osTray:
      ~(alertsAsBuilt_alertsProtocol_n_864["wasReconnect"]))
    /\ (\A alertsAsBuilt_alertsProtocol_p_872 \in alertsAsBuilt_alertsProtocol_inFlightPush:
      ~(alertsAsBuilt_alertsProtocol_p_872["wasReconnect"]))

(*
  @type: (() => Bool);
*)
alertsAsBuilt_alertsProtocol_noSelfAlert ==
  (\A alertsAsBuilt_alertsProtocol_n_886 \in alertsAsBuilt_alertsProtocol_osTray:
      alertsAsBuilt_alertsProtocol_n_886["actor"]
        /= alertsAsBuilt_alertsProtocol_n_886["target"])
    /\ (\A alertsAsBuilt_alertsProtocol_p_897 \in alertsAsBuilt_alertsProtocol_inFlightPush:
      alertsAsBuilt_alertsProtocol_p_897["actor"]
        /= alertsAsBuilt_alertsProtocol_p_897["target"])

(*
  @type: (() => Bool);
*)
alertsAsBuilt_alertsProtocol_noAlertWhileFocused ==
  ~alertsAsBuilt_alertsProtocol_shownWhileFocused

(*
  @type: (() => Bool);
*)
q_init == alertsAsBuilt_alertsProtocol_init

(*
  @type: ((Str, Int) => Str);
*)
alertsAsBuilt_alertsProtocol_serverTag(alertsAsBuilt_alertsProtocol_kind_143, alertsAsBuilt_alertsProtocol_eid_143) ==
  IF alertsAsBuilt_alertsProtocol_hasFix("dedupTag")
  THEN alertsAsBuilt_alertsProtocol_sharedTag(alertsAsBuilt_alertsProtocol_kind_143,
  alertsAsBuilt_alertsProtocol_eid_143)
  ELSE IF alertsAsBuilt_alertsProtocol_kind_143 = "join"
  THEN "join-server-ts"
  ELSE "chat-server-ts"

(*
  @type: ((Str, Int) => Str);
*)
alertsAsBuilt_alertsProtocol_clientTag(alertsAsBuilt_alertsProtocol_kind_162, alertsAsBuilt_alertsProtocol_eid_162) ==
  IF alertsAsBuilt_alertsProtocol_hasFix("dedupTag")
  THEN alertsAsBuilt_alertsProtocol_sharedTag(alertsAsBuilt_alertsProtocol_kind_162,
  alertsAsBuilt_alertsProtocol_eid_162)
  ELSE IF alertsAsBuilt_alertsProtocol_kind_162 = "join"
  THEN "join-client-ts"
  ELSE "chat-client-ts"

(*
  @type: (() => Bool);
*)
alertsAsBuilt_alertsProtocol_allAlertSafety ==
  ((alertsAsBuilt_alertsProtocol_noDuplicateAlert
        /\ alertsAsBuilt_alertsProtocol_noSpuriousReconnectAlert)
      /\ alertsAsBuilt_alertsProtocol_noSelfAlert)
    /\ alertsAsBuilt_alertsProtocol_noAlertWhileFocused

(*
  @type: ((Str) => Bool);
*)
alertsAsBuilt_alertsProtocol_joinRoom(alertsAsBuilt_alertsProtocol_actor_316) ==
  LET (*
    @type: (() => { inRoom: Bool, pushSubscribed: Bool, tab: Str });
  *)
  alertsAsBuilt_alertsProtocol_u ==
    alertsAsBuilt_alertsProtocol_users[alertsAsBuilt_alertsProtocol_actor_316]
  IN
  LET (*
    @type: (() => Int);
  *)
  alertsAsBuilt_alertsProtocol_eid == alertsAsBuilt_alertsProtocol_nextEventId
  IN
  LET (*
    @type: (() => Set({ actor: Str, eventId: Int, kind: Str, tag: Str, target: Str, wasReconnect: Bool }));
  *)
  alertsAsBuilt_alertsProtocol_pushes ==
    {
      ([eventId |-> alertsAsBuilt_alertsProtocol_eid,
        actor |-> alertsAsBuilt_alertsProtocol_actor_316,
        target |-> alertsAsBuilt_alertsProtocol_t_226,
        kind |-> "join",
        tag |->
          alertsAsBuilt_alertsProtocol_serverTag("join", (alertsAsBuilt_alertsProtocol_eid)),
        wasReconnect |-> FALSE]):
        alertsAsBuilt_alertsProtocol_t_226 \in
          {
            alertsAsBuilt_alertsProtocol_t_208 \in
              alertsAsBuilt_alertsProtocol_USERS:
              alertsAsBuilt_alertsProtocol_t_208
                  /= alertsAsBuilt_alertsProtocol_actor_316
                /\ alertsAsBuilt_alertsProtocol_users[
                  alertsAsBuilt_alertsProtocol_t_208
                ][
                  "pushSubscribed"
                ]
          }
    }
  IN
  LET (*
    @type: (() => Set({ actor: Str, eventId: Int, kind: Str, source: Str, tag: Str, target: Str, wasReconnect: Bool }));
  *)
  alertsAsBuilt_alertsProtocol_localNotifs ==
    {
      ([target |-> alertsAsBuilt_alertsProtocol_t_268,
        tag |->
          alertsAsBuilt_alertsProtocol_clientTag("join", (alertsAsBuilt_alertsProtocol_eid)),
        eventId |-> alertsAsBuilt_alertsProtocol_eid,
        actor |-> alertsAsBuilt_alertsProtocol_actor_316,
        kind |-> "join",
        source |-> "local",
        wasReconnect |-> FALSE]):
        alertsAsBuilt_alertsProtocol_t_268 \in
          {
            alertsAsBuilt_alertsProtocol_t_248 \in
              alertsAsBuilt_alertsProtocol_USERS:
              (alertsAsBuilt_alertsProtocol_t_248
                    /= alertsAsBuilt_alertsProtocol_actor_316
                  /\ alertsAsBuilt_alertsProtocol_users[
                    alertsAsBuilt_alertsProtocol_t_248
                  ][
                    "inRoom"
                  ])
                /\ alertsAsBuilt_alertsProtocol_users[
                  alertsAsBuilt_alertsProtocol_t_248
                ][
                  "tab"
                ]
                  = "background"
          }
    }
  IN
  ~((alertsAsBuilt_alertsProtocol_u)["inRoom"])
    /\ alertsAsBuilt_alertsProtocol_nextEventId
      <= alertsAsBuilt_alertsProtocol_MAX_EVENTS
    /\ alertsAsBuilt_alertsProtocol_nextEventId'
      := alertsAsBuilt_alertsProtocol_nextEventId + 1
    /\ alertsAsBuilt_alertsProtocol_users'
      := (LET (*
        @type: (() => (Str -> { inRoom: Bool, pushSubscribed: Bool, tab: Str }));
      *)
      __quint_var0 == alertsAsBuilt_alertsProtocol_users
      IN
      LET (*@type: (() => Set(Str)); *) __quint_var1 == DOMAIN __quint_var0 IN
      [
        __quint_var2 \in
          {alertsAsBuilt_alertsProtocol_actor_316} \union __quint_var1 |->
          IF __quint_var2 = alertsAsBuilt_alertsProtocol_actor_316
          THEN [
            [ (alertsAsBuilt_alertsProtocol_u) EXCEPT !["inRoom"] = TRUE ] EXCEPT
              !["tab"] = "focused"
          ]
          ELSE (__quint_var0)[__quint_var2]
      ])
    /\ alertsAsBuilt_alertsProtocol_inFlightPush'
      := alertsAsBuilt_alertsProtocol_inFlightPush
        \union alertsAsBuilt_alertsProtocol_pushes
    /\ alertsAsBuilt_alertsProtocol_osTray'
      := alertsAsBuilt_alertsProtocol_upsertTray(alertsAsBuilt_alertsProtocol_osTray,
      (alertsAsBuilt_alertsProtocol_localNotifs))
    /\ alertsAsBuilt_alertsProtocol_shownWhileFocused'
      := alertsAsBuilt_alertsProtocol_shownWhileFocused
    /\ alertsAsBuilt_alertsProtocol_lastAction' := "joinRoom"

(*
  @type: ((Str) => Bool);
*)
alertsAsBuilt_alertsProtocol_reconnectTakeover(alertsAsBuilt_alertsProtocol_actor_447) ==
  LET (*
    @type: (() => { inRoom: Bool, pushSubscribed: Bool, tab: Str });
  *)
  alertsAsBuilt_alertsProtocol_u ==
    alertsAsBuilt_alertsProtocol_users[alertsAsBuilt_alertsProtocol_actor_447]
  IN
  LET (*
    @type: (() => Int);
  *)
  alertsAsBuilt_alertsProtocol_eid == alertsAsBuilt_alertsProtocol_nextEventId
  IN
  LET (*
    @type: (() => Bool);
  *)
  alertsAsBuilt_alertsProtocol_emit ==
    ~(alertsAsBuilt_alertsProtocol_hasFix("silentTakeover"))
  IN
  LET (*
    @type: (() => Set({ actor: Str, eventId: Int, kind: Str, tag: Str, target: Str, wasReconnect: Bool }));
  *)
  alertsAsBuilt_alertsProtocol_pushes ==
    IF alertsAsBuilt_alertsProtocol_emit
    THEN {
      ([eventId |-> alertsAsBuilt_alertsProtocol_eid,
        actor |-> alertsAsBuilt_alertsProtocol_actor_447,
        target |-> alertsAsBuilt_alertsProtocol_t_361,
        kind |-> "join",
        tag |->
          alertsAsBuilt_alertsProtocol_serverTag("join", (alertsAsBuilt_alertsProtocol_eid)),
        wasReconnect |-> TRUE]):
        alertsAsBuilt_alertsProtocol_t_361 \in
          {
            alertsAsBuilt_alertsProtocol_t_343 \in
              alertsAsBuilt_alertsProtocol_USERS:
              alertsAsBuilt_alertsProtocol_t_343
                  /= alertsAsBuilt_alertsProtocol_actor_447
                /\ alertsAsBuilt_alertsProtocol_users[
                  alertsAsBuilt_alertsProtocol_t_343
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
  alertsAsBuilt_alertsProtocol_localNotifs ==
    IF alertsAsBuilt_alertsProtocol_emit
    THEN {
      ([target |-> alertsAsBuilt_alertsProtocol_t_406,
        tag |->
          alertsAsBuilt_alertsProtocol_clientTag("join", (alertsAsBuilt_alertsProtocol_eid)),
        eventId |-> alertsAsBuilt_alertsProtocol_eid,
        actor |-> alertsAsBuilt_alertsProtocol_actor_447,
        kind |-> "join",
        source |-> "local",
        wasReconnect |-> TRUE]):
        alertsAsBuilt_alertsProtocol_t_406 \in
          {
            alertsAsBuilt_alertsProtocol_t_386 \in
              alertsAsBuilt_alertsProtocol_USERS:
              (alertsAsBuilt_alertsProtocol_t_386
                    /= alertsAsBuilt_alertsProtocol_actor_447
                  /\ alertsAsBuilt_alertsProtocol_users[
                    alertsAsBuilt_alertsProtocol_t_386
                  ][
                    "inRoom"
                  ])
                /\ alertsAsBuilt_alertsProtocol_users[
                  alertsAsBuilt_alertsProtocol_t_386
                ][
                  "tab"
                ]
                  = "background"
          }
    }
    ELSE {}
  IN
  (alertsAsBuilt_alertsProtocol_u)["inRoom"]
    /\ alertsAsBuilt_alertsProtocol_nextEventId
      <= alertsAsBuilt_alertsProtocol_MAX_EVENTS
    /\ alertsAsBuilt_alertsProtocol_nextEventId'
      := alertsAsBuilt_alertsProtocol_nextEventId + 1
    /\ alertsAsBuilt_alertsProtocol_users' := alertsAsBuilt_alertsProtocol_users
    /\ alertsAsBuilt_alertsProtocol_inFlightPush'
      := alertsAsBuilt_alertsProtocol_inFlightPush
        \union alertsAsBuilt_alertsProtocol_pushes
    /\ alertsAsBuilt_alertsProtocol_osTray'
      := alertsAsBuilt_alertsProtocol_upsertTray(alertsAsBuilt_alertsProtocol_osTray,
      (alertsAsBuilt_alertsProtocol_localNotifs))
    /\ alertsAsBuilt_alertsProtocol_shownWhileFocused'
      := alertsAsBuilt_alertsProtocol_shownWhileFocused
    /\ alertsAsBuilt_alertsProtocol_lastAction' := "reconnectTakeover"

(*
  @type: ((Str) => Bool);
*)
alertsAsBuilt_alertsProtocol_sendRoomChat(alertsAsBuilt_alertsProtocol_actor_572) ==
  LET (*
    @type: (() => { inRoom: Bool, pushSubscribed: Bool, tab: Str });
  *)
  alertsAsBuilt_alertsProtocol_u ==
    alertsAsBuilt_alertsProtocol_users[alertsAsBuilt_alertsProtocol_actor_572]
  IN
  LET (*
    @type: (() => Int);
  *)
  alertsAsBuilt_alertsProtocol_eid == alertsAsBuilt_alertsProtocol_nextEventId
  IN
  LET (*
    @type: (() => Set({ actor: Str, eventId: Int, kind: Str, tag: Str, target: Str, wasReconnect: Bool }));
  *)
  alertsAsBuilt_alertsProtocol_pushes ==
    {
      ([eventId |-> alertsAsBuilt_alertsProtocol_eid,
        actor |-> alertsAsBuilt_alertsProtocol_actor_572,
        target |-> alertsAsBuilt_alertsProtocol_t_487,
        kind |-> "chat",
        tag |->
          alertsAsBuilt_alertsProtocol_serverTag("chat", (alertsAsBuilt_alertsProtocol_eid)),
        wasReconnect |-> FALSE]):
        alertsAsBuilt_alertsProtocol_t_487 \in
          {
            alertsAsBuilt_alertsProtocol_t_469 \in
              alertsAsBuilt_alertsProtocol_USERS:
              alertsAsBuilt_alertsProtocol_t_469
                  /= alertsAsBuilt_alertsProtocol_actor_572
                /\ alertsAsBuilt_alertsProtocol_users[
                  alertsAsBuilt_alertsProtocol_t_469
                ][
                  "pushSubscribed"
                ]
          }
    }
  IN
  LET (*
    @type: (() => Set({ actor: Str, eventId: Int, kind: Str, source: Str, tag: Str, target: Str, wasReconnect: Bool }));
  *)
  alertsAsBuilt_alertsProtocol_localNotifs ==
    {
      ([target |-> alertsAsBuilt_alertsProtocol_t_529,
        tag |->
          alertsAsBuilt_alertsProtocol_clientTag("chat", (alertsAsBuilt_alertsProtocol_eid)),
        eventId |-> alertsAsBuilt_alertsProtocol_eid,
        actor |-> alertsAsBuilt_alertsProtocol_actor_572,
        kind |-> "chat",
        source |-> "local",
        wasReconnect |-> FALSE]):
        alertsAsBuilt_alertsProtocol_t_529 \in
          {
            alertsAsBuilt_alertsProtocol_t_509 \in
              alertsAsBuilt_alertsProtocol_USERS:
              (alertsAsBuilt_alertsProtocol_t_509
                    /= alertsAsBuilt_alertsProtocol_actor_572
                  /\ alertsAsBuilt_alertsProtocol_users[
                    alertsAsBuilt_alertsProtocol_t_509
                  ][
                    "inRoom"
                  ])
                /\ alertsAsBuilt_alertsProtocol_users[
                  alertsAsBuilt_alertsProtocol_t_509
                ][
                  "tab"
                ]
                  = "background"
          }
    }
  IN
  (alertsAsBuilt_alertsProtocol_u)["inRoom"]
    /\ (alertsAsBuilt_alertsProtocol_u)["tab"] = "focused"
    /\ alertsAsBuilt_alertsProtocol_nextEventId
      <= alertsAsBuilt_alertsProtocol_MAX_EVENTS
    /\ alertsAsBuilt_alertsProtocol_nextEventId'
      := alertsAsBuilt_alertsProtocol_nextEventId + 1
    /\ alertsAsBuilt_alertsProtocol_users' := alertsAsBuilt_alertsProtocol_users
    /\ alertsAsBuilt_alertsProtocol_inFlightPush'
      := alertsAsBuilt_alertsProtocol_inFlightPush
        \union alertsAsBuilt_alertsProtocol_pushes
    /\ alertsAsBuilt_alertsProtocol_osTray'
      := alertsAsBuilt_alertsProtocol_upsertTray(alertsAsBuilt_alertsProtocol_osTray,
      (alertsAsBuilt_alertsProtocol_localNotifs))
    /\ alertsAsBuilt_alertsProtocol_shownWhileFocused'
      := alertsAsBuilt_alertsProtocol_shownWhileFocused
    /\ alertsAsBuilt_alertsProtocol_lastAction' := "sendRoomChat"

(*
  @type: (() => Bool);
*)
q_inv ==
  (alertsAsBuilt_alertsProtocol_allAlertSafety
      /\ alertsAsBuilt_alertsProtocol_allAlertSafety)

(*
  @type: (() => Bool);
*)
alertsAsBuilt_alertsProtocol_step ==
  \E alertsAsBuilt_alertsProtocol_u \in alertsAsBuilt_alertsProtocol_USERS:
    alertsAsBuilt_alertsProtocol_joinRoom(alertsAsBuilt_alertsProtocol_u)
      \/ alertsAsBuilt_alertsProtocol_reconnectTakeover(alertsAsBuilt_alertsProtocol_u)
      \/ alertsAsBuilt_alertsProtocol_sendRoomChat(alertsAsBuilt_alertsProtocol_u)
      \/ alertsAsBuilt_alertsProtocol_setTabFocus(alertsAsBuilt_alertsProtocol_u,
      "background")
      \/ alertsAsBuilt_alertsProtocol_setTabFocus(alertsAsBuilt_alertsProtocol_u,
      "focused")
      \/ alertsAsBuilt_alertsProtocol_closeTab(alertsAsBuilt_alertsProtocol_u)
      \/ alertsAsBuilt_alertsProtocol_togglePushSub(alertsAsBuilt_alertsProtocol_u)
      \/ (Cardinality(alertsAsBuilt_alertsProtocol_inFlightPush) > 0
        /\ (\E alertsAsBuilt_alertsProtocol_pkt \in alertsAsBuilt_alertsProtocol_inFlightPush:
          alertsAsBuilt_alertsProtocol_swReceivePush(alertsAsBuilt_alertsProtocol_pkt)))

(*
  @type: (() => Bool);
*)
q_step == alertsAsBuilt_alertsProtocol_step

================================================================================
