"""Offline checks for invitation binding, confidentiality and movement."""

import unittest
from unittest.mock import patch

from installer.union import (BattleRoute, Presence, RelayPacer, decode, encode, new_code, pack_inputs, room_key,
                             unpack_inputs, valid_inputs, valid_pose)


class UnionRoomTests(unittest.TestCase):
    def setUp(self):
        self.key = bytes(range(32))
        self.clients = []
        for seat, name in enumerate(("ASH", "Leaf"), 1):
            state = Presence(self.key, seat, "abc")
            state.join({
                "kind": "union",
                "profile": {"rulesetId": "kanto_presence", "fingerprint": "abc"},
                "avatar": {"name": name, "trainerId": 10 + seat, "gender": seat - 1,
                           "version": "firered", "private": "local only"},
            })
            state.pose = dict(x=10, y=21, tx=10, ty=21, face="up", frames=0, serial=1)
            self.clients.append(state)

    def pair(self):
        a, b = self.clients
        b.receive(a.heartbeat())
        self.assertFalse(b.matched)
        a.receive(b.heartbeat())
        b.receive(a.heartbeat())
        self.assertTrue(a.matched and b.matched)
        return a, b

    def test_direct_requires_both_votes_on_first_addressed_message(self):
        for host, guest in ((False, False), (False, True), (True, False), (True, True)):
            self.clients = [Presence(self.key, n, "abc", allow_direct=vote)
                            for n, vote in enumerate((host, guest), 1)]
            self.assertFalse(any(c.can_connect_direct for c in self.clients))
            a, b = self.pair()
            for c in (a, b):
                self.assertEqual(c.can_connect_direct, host and guest)
                if not c.can_connect_direct:
                    c.direct = object()
                    self.assertNotIn("ice", decode(self.key, c.heartbeat()))
            b.direct = None
            b.allow_direct = not guest
            a.receive(b.heartbeat())
            self.assertEqual(a.can_connect_direct, host and guest)

    def test_missing_consent_and_stale_dependencies(self):
        from installer.union import private_bridge
        a, b = self.clients
        a.allow_direct = True
        b.receive(a.heartbeat())
        packet = decode(self.key, b.heartbeat())
        del packet["p2p"]
        a.receive(encode(self.key, packet))
        self.assertTrue(a.matched)
        self.assertFalse(a.can_connect_direct)
        with patch("installer.union.metadata.version", return_value="0"):
            with private_bridge() as env:
                self.assertEqual(env, {})

    def test_bridge_limits_concurrent_clients_and_releases_slots(self):
        import socket
        import threading
        from contextlib import ExitStack
        from installer.union import private_bridge
        entered = threading.Semaphore(0)

        def wait_until_closed(conn, *args):
            with conn:
                conn.settimeout(3)
                entered.release()
                conn.recv(1)

        with patch("installer.union.handle", side_effect=wait_until_closed), private_bridge() as env:
            if not env:
                self.skipTest("optional online dependencies unavailable")
            host, port = env["KANTO_UNION_ADDR"].split(":")
            with ExitStack() as stack:
                for _ in range(4):
                    stack.enter_context(socket.create_connection((host, int(port)), 2))
                    self.assertTrue(entered.acquire(timeout=2))
                with socket.create_connection((host, int(port)), 2) as extra:
                    self.assertEqual(extra.recv(1), b"")
            self.assertFalse(entered.acquire(timeout=.05))
            with socket.create_connection((host, int(port)), 2):
                self.assertTrue(entered.acquire(timeout=2))

    def test_limits_preserve_order_and_recover_after_burst(self):
        from installer.union import RateLimit
        with patch("installer.union.time.monotonic", return_value=10) as clock:
            a, b = self.pair()
            a.messages = RateLimit(2, 1)
            a.receive(b.heartbeat())
            seq = a.received
            late = b.heartbeat()
            a.receive(late)
            self.assertEqual(a.received, seq)
            clock.return_value += .5
            a.receive(late)
            self.assertEqual(a.received, seq+1)
            a.controls = RateLimit(1, 1)
            event = dict(trade=dict(op="invite", id="1"*64, data=""), event=1)
            a.exchange(event)
            a.exchange(event)
            with self.assertRaises(ValueError):
                a.exchange(dict(event, event=2))
            self.assertEqual(a.got_event, 1)
            self.assertEqual(len(a.inbox), 1)

    def test_latency_echo_and_rolling_gaps(self):
        with patch("installer.union.time.monotonic", return_value=2.0) as clock:
            a, b = self.pair()
            self.assertTrue(b.send_now)
            clock.return_value = 2.065
            reply = b.heartbeat()  # 65 ms waiting for our outgoing slot
            clock.return_value = 2.148
            a.receive(reply)
            self.assertEqual(a.stats.rtt, 83)
            self.assertEqual(a.stats.loss, 0)
            b.heartbeat()
            a.receive(b.heartbeat())
            self.assertEqual(a.stats.loss, 25)
            for _ in range(100):
                clock.return_value += .125
                a.receive(b.heartbeat())
            self.assertEqual(a.stats.loss, 0)
            self.assertEqual(a.stats.rtt, 83)

    def test_rules_and_timing_tiers_are_bounded(self):
        from installer.union import valid_trade
        for op in ("journey", "walk", "walk_yes"):
            for flag in ("0", "1", "", "00", "2", "f", "1\n", 1):
                self.assertEqual(valid_trade(dict(op=op, id="a"*64, data=flag)), flag in ("0", "1"))
        for op in ("challenge", "join"):
            for flags in ("010", "101", "111", "000", "001", "110", "100", "011"):
                self.assertTrue(valid_trade(dict(op=op, id="a"*64, data=flags)))
            for bad in ("", "00", "0110", "002", "abc", "0 0"):
                self.assertFalse(valid_trade(dict(op=op, id="a"*64, data=bad)))
        for tier in ("0", "1", "2", "3", "4", "5", "6", "a", ""):
            self.assertEqual(valid_trade(dict(op="check", id="a"*64, data="b"*72+tier)),
                             tier in ("0", "1", "2", "3", "4", "5"))

    def test_pacing_bounds_input_bursts_even_with_probes_and_checks(self):
        pacer = RelayPacer()
        sent = []
        for tick in range(1000):
            now = tick / 1000
            pacer.request()
            if pacer.ready(now):
                sent.append(tick)
                pacer.published(now, True)
        self.assertEqual(sent, list(range(0, 1000, 125)))
        self.assertFalse(pacer.ready(.999))
        self.assertTrue(pacer.ready(1))

    def test_handshake_and_first_inputs_share_the_burst_limit(self):
        pacer = RelayPacer()
        for i in range(9):
            pacer.request()
            self.assertTrue(pacer.ready(i / 10))
            pacer.published(i / 10, i == 8)
        pacer.request(True)
        self.assertFalse(pacer.ready(1))
        self.assertTrue(pacer.ready(1.1))

    def test_input_change_can_spend_only_bounded_slack(self):
        pacer = RelayPacer()
        pacer.published(10, True)
        pacer.request(True)
        pacer.request()  # A check or a hold must not erase a pending tap.
        self.assertFalse(pacer.ready(10.040))
        self.assertTrue(pacer.ready(10.050))
        pacer.published(10.050, True)
        pacer.request(True)
        self.assertFalse(pacer.ready(10.100))
        self.assertTrue(pacer.ready(10.175))
        sent = []
        for tick in range(10000):
            now = 11 + tick / 1000
            pacer.request(True)
            if pacer.ready(now):
                sent.append(tick)
                pacer.published(now, True)
        self.assertLessEqual(len(sent), 81)

    def test_asymmetric_fallback_requires_two_fresh_votes(self):
        a, b = self.pair()
        a.inputs = dict(id="a"*64, first=1, keys="7f"*6)
        a.route.update(0, True, True)
        b.route.update(0, False, False)
        self.assertEqual(a.route.mode, "checking")
        self.assertEqual(b.route.mode, "ask")
        a.receive(b.heartbeat())
        a.route.update(1, True, True)
        self.assertEqual(a.route.mode, "ask")
        a.route.accept()
        packet = a.heartbeat()
        self.assertNotIn("inputs", decode(self.key, packet))
        b.receive(packet)
        self.assertEqual(a.route.mode, "waiting")
        self.assertEqual(b.route.mode, "ask")
        self.assertIsNone(b.remote_inputs)
        b.route.accept()
        a.receive(b.heartbeat())
        b.receive(a.heartbeat())
        self.assertEqual(a.route.mode, "relay")
        self.assertEqual(b.remote_inputs, a.inputs)
        self.assertEqual(Presence(self.key, 1, "abc").route.mode, "checking")

    def test_direct_never_mirrors_inputs_and_requires_consent_after_outage(self):
        a, b = self.pair()
        for peer in (a, b):
            peer.route.update(0, True, True)
        a.receive(b.heartbeat())
        b.receive(a.heartbeat())
        a.inputs = dict(id="a"*64, first=1, keys="7f"*6)
        self.assertEqual(a.route.mode, "direct")
        self.assertNotIn("inputs", decode(self.key, a.heartbeat()))
        a.route.update(2, True, False)
        a.route.update(2.8, True, True)
        a.route.update(5, True, False)
        self.assertEqual(a.route.mode, "direct")
        a.route.update(6.1, True, False)
        self.assertEqual(a.route.mode, "ask")
        packet = a.heartbeat()
        self.assertNotIn("inputs", decode(self.key, packet))
        b.receive(packet)
        b.route.update(7, True, True)
        self.assertEqual(b.route.mode, "ask")
        self.assertIsNone(b.remote_inputs)

    def test_stalled_negotiation_and_unsolicited_accept(self):
        route = BattleRoute()
        route.update(3, True, False)
        route.accept()
        route.update(16, True, False)
        self.assertEqual(route.mode, "checking")
        route.update(17, True, False)
        self.assertEqual(route.mode, "ask")
        route.update(18, True, True)
        self.assertEqual(route.mode, "ask")

    def test_motion_updates_without_another_plaza_join(self):
        a, b = self.pair()
        a.receive(b.heartbeat())
        original = a.plaza()
        b.pose.update(ty=20, frames=16, serial=2)
        a.receive(b.heartbeat())
        self.assertEqual(a.remote, b.pose)
        b.pose.update(y=20, frames=0, serial=3)
        a.receive(b.heartbeat())
        self.assertEqual(a.remote, b.pose)
        self.assertEqual(a.plaza(), original)

    def test_stale_or_conflicting_steps_cannot_rewind_a_player(self):
        a, b = self.pair()
        b.pose.update(serial=5)
        a.receive(b.heartbeat())
        for serial in (4, 5):
            b.pose.update(serial=serial, ty=20, frames=16)
            a.receive(b.heartbeat())
            self.assertEqual(a.remote["ty"], 21)
        self.assertEqual(a.received, 2)

    def test_only_bounded_cardinal_steps_and_stationary_turns(self):
        pose = self.clients[0].pose
        self.assertTrue(valid_pose(dict(pose, face="down")))
        self.assertTrue(valid_pose(dict(pose, tx=11, face="right", frames=8)))
        for invalid in (None, [], {}, dict(pose, ty=20), dict(pose, serial=True),
                        dict(pose, frames=-1), dict(pose, tx=9, ty=20, frames=16),
                        dict(pose, x=25, tx=25), dict(pose, y=-1, ty=-1),
                        dict(pose, frames=16, ty=22), dict(pose, face=[]),
                        dict(pose, extra="unrelated"), dict(pose, ty=19, frames=16)):
            self.assertFalse(valid_pose(invalid))

    def test_walk_poses_are_scoped_and_bounded(self):
        base = dict(self.clients[0].pose, walk="c"*64, visit=1, area=3, x=26, tx=26, y=27, ty=27)
        self.assertTrue(valid_pose(base))
        hop = dict(base, ty=29, face="down", frames=32)
        self.assertTrue(valid_pose(hop))
        self.assertTrue(valid_pose(dict(hop, ty=27, tx=24, face="left")))
        for update in (dict(frames=16), dict(ty=30), dict(face="up"), dict(tx=27)):
            self.assertFalse(valid_pose(dict(hop, **update)))
        self.assertFalse(valid_pose(dict(self.clients[0].pose, x=5, tx=5, y=4, ty=6, face="down", frames=32)))
        for update in (dict(walk=""), dict(walk=1), dict(visit=0), dict(visit=True),
                       dict(area=[]), dict(area=2), dict(area=4), dict(area=5),
                       dict(x=47, tx=48, face="right", frames=16), dict(y=40, ty=40)):
            self.assertFalse(valid_pose(dict(base, **update)))
        for area, width, height in ((5, 24, 80), (6, 15, 12), (7, 54, 69),
                                    (8, 15, 12), (9, 48, 40), (10, 19, 18), (11, 84, 20), (12, 108, 20),
                                    (13, 48, 40), (14, 49, 40), (15, 48, 40), (16, 48, 40),
                                    (17, 17, 20), (18, 24, 40), (19, 72, 20), (20, 15, 11), (21, 10, 9)):
            corner = dict(base, area=area, x=width-1, tx=width-1, y=height-1, ty=height-1)
            self.assertTrue(valid_pose(corner))
            self.assertFalse(valid_pose(dict(corner, x=width, tx=width)))
            self.assertFalse(valid_pose(dict(corner, y=height, ty=height)))
        for key in ("walk", "area", "visit"):
            self.assertFalse(valid_pose({k: v for k, v in base.items() if k != key}))

    def test_story_snapshot_and_formation(self):
        host, guest = self.pair()
        ident = "d"*64
        pose = dict(host.pose, serial=2, walk=ident, visit=10, area=1425, x=143, tx=143, y=159, ty=159, field="0000001e00000")
        self.assertTrue(valid_pose(pose))
        for change in (dict(field="xyz"), dict(field="0"*4097), dict(field=None), dict(area=1512),
                       dict(area=3), dict(y=160, ty=160), dict(save="private")):
            self.assertFalse(valid_pose(dict(pose, **change)))
        host.pose = pose
        for op, data in (("journey", "1"), ("depart", ""), ("formation", "a"*240)):
            event = dict(op=op, id=ident, data=data)
            host.queue(event)
            guest.receive(host.heartbeat())
            self.assertEqual(guest.inbox.popleft(), event)
            self.assertEqual(guest.remote, pose)
            host.receive(guest.heartbeat())
        for data in ("1", "0"*2049, "q"*40):
            with self.assertRaises(ValueError):
                host.queue(dict(op="formation", id=ident, data=data))

    def test_walk_events_and_return_share_one_plaza_connection(self):
        host, guest = self.pair()
        ident = "c"*64
        for sender, receiver, op in ((host, guest, "walk"), (guest, host, "walk_yes"),
                                     (host, guest, "walk_start"), (guest, host, "rustle"),
                                     (host, guest, "wild"), (guest, host, "spot"),
                                     (host, guest, "trainer"), (host, guest, "scene"),
                                     (host, guest, "chapter"), (guest, host, "walk_end")):
            key = "0000000400000001"
            data = {"walk": "0", "walk_yes": "0", "walk_start": "01"+"0"*14,
                    "rustle": key+"0a09", "wild": key+"201020304100313040",
                    "spot": key+"08e090d", "trainer": key+"10102030408e"+"0"*10,
                    "scene": key+"02", "chapter": "03"+"0"*14}.get(op, "")
            event = dict(id=ident, op=op, data=data)
            with self.assertRaises(ValueError):
                sender.queue(dict(event, data=data+"f"))
            if data:
                with self.assertRaises(ValueError):
                    sender.queue(dict(event, data="z"*16))
            sender.queue(event)
            if op == "walk_start":
                sender.pose.update(walk=ident, area=3, visit=3, x=26, tx=26, serial=2)
            receiver.receive(sender.heartbeat())
            receiver.receive(sender.heartbeat())
            self.assertEqual(receiver.inbox.popleft(), event)
            self.assertFalse(receiver.inbox)
            self.assertEqual(receiver.remote, sender.pose)
            sender.receive(receiver.heartbeat())
        host.pose = dict(guest.pose, serial=3)
        guest.receive(host.heartbeat())
        self.assertEqual(guest.remote, host.pose)
        self.assertNotIn("walk", guest.remote)

    def test_invites(self):
        code = new_code()
        self.assertRegex(code, "^[A-HJ-NP-Z2-9]{12}$")
        self.assertEqual(room_key(code), room_key(code))
        for bad in (None, "", "A"*11, "A"*13, "I"*12, "0"*12):
            with self.assertRaises(ValueError):
                room_key(bad)

    def test_coop_settlement_accepts_only_the_result_digest(self):
        host, guest = self.pair()
        event = dict(id="c"*64, op="settled", data="b"*64)
        for data in ("", "0"*63, "f"*65, "g"*64, {"exp": 100}):
            with self.assertRaises(ValueError):
                host.queue(dict(event, data=data))
        host.queue(event)
        guest.receive(host.heartbeat())
        guest.receive(host.heartbeat())
        self.assertEqual(list(guest.inbox), [event])

    def test_no_save_fields_and_no_plaintext(self):
        a, b = self.pair()
        packet = b.heartbeat()
        self.assertNotIn(b"Leaf", packet)
        data = decode(self.key, packet)
        self.assertNotIn("private", data)
        self.assertNotIn("trainer", data)
        self.assertEqual(a.plaza()["instance"], b.plaza()["instance"])
        self.assertEqual(a.peer, b.me)
        self.assertEqual(b.peer, a.me)
        self.assertNotEqual(packet, encode(self.key, data))

    def test_only_one_guest_and_one_session(self):
        a, b = self.pair()
        rival = Presence(self.key, 2, "abc")
        rival.target = a.id
        rival.seq = 99
        a.receive(rival.heartbeat(leaving=True))
        self.assertEqual(a.peer, b.me)
        self.assertFalse(a.left)
        fresh = Presence(self.key, 1, "abc")
        fresh.receive(b.heartbeat())
        self.assertFalse(fresh.matched)
        a.receive(b.heartbeat(leaving=True))
        self.assertTrue(a.left)

    def test_ignore_self_other_rooms_tampering_and_stale_messages(self):
        a, b = self.clients
        b.receive(a.heartbeat())
        packet = b.heartbeat()
        data = decode(self.key, packet)
        a.receive(a.heartbeat())
        a.receive(encode(bytes(32), data))
        a.receive(packet[:-1] + bytes([packet[-1] ^ 1]))
        a.receive(encode(self.key, dict(data, name="bad\n")))
        self.assertIsNone(a.peer)
        a.receive(packet)
        a.receive(encode(self.key, dict(data, leaving=True)))
        self.assertFalse(a.left)

    def test_mismatched_game_does_not_join(self):
        a, b = self.clients
        b.fingerprint = "def"
        b.receive(a.heartbeat())
        with self.assertRaisesRegex(ValueError, "fingerprints"):
            a.receive(b.heartbeat())
        self.assertIsNone(a.peer)

    def test_trade_retransmission_does_not_duplicate_or_skip(self):
        a, b = self.pair()
        invite = dict(op="invite", id="a"*64, data="")
        offer = dict(op="offer", id="a"*64, data="x"*1800)
        a.queue(invite)
        a.queue(offer)
        a.heartbeat()  # lost invite
        b.receive(a.heartbeat())
        b.heartbeat()  # lost acknowledgement
        b.receive(a.heartbeat())
        self.assertEqual(list(b.inbox), [invite])
        a.receive(b.heartbeat())
        b.receive(a.heartbeat())
        a.receive(b.heartbeat())
        self.assertEqual(list(b.inbox), [invite, offer])
        self.assertFalse(a.outbox)

    def test_battle_inputs_can_overlap_without_blocking_reliable_events(self):
        a, b = self.pair()
        for peer in (a, b):
            peer.route.local = peer.route.peer = "yes"
        match = "d"*64
        sample = "7f7f7f7f0010"
        a.inputs = dict(id=match, first=1, keys=sample)
        a.queue(dict(op="start", id=match, data="1"*64))
        lost = a.heartbeat()
        a.inputs = dict(id=match, first=1, keys=sample*2)
        packet = a.heartbeat()
        self.assertNotIn(sample.encode(), packet)
        b.receive(packet)
        b.receive(lost)
        self.assertEqual(b.remote_inputs, a.inputs)
        self.assertEqual(len(b.inbox), 1)
        a.receive(b.heartbeat())
        self.assertFalse(a.outbox)

    def test_input_runs_preserve_taps_and_bound_expansion(self):
        hold, tap = "7f7f7f7f0000", "7f7f7f7f0010"
        for keys in (hold*48, hold*22+tap+hold*25, (tap+hold)*24):
            packet = dict(id="f"*64, first=1, keys=keys)
            self.assertEqual(unpack_inputs(pack_inputs(packet)), packet)
        for bad in ("", "ff"+hold, "00"+hold, "30"+hold+"01"+tap, "01"+tap+"0"):
            self.assertIsNone(unpack_inputs(dict(packet, keys=bad)))

    def test_battle_messages_have_bounded_fields(self):
        a, b = self.pair()
        packet = dict(id="f"*64, first=12, keys="0"*576)
        self.assertTrue(valid_inputs(packet))
        for bad in (None, [], dict(packet, first=True), dict(packet, first=0),
                    dict(packet, keys="a"*588), dict(packet, keys="a"*13),
                    dict(packet, id="d"), dict(packet, hp=100)):
            self.assertFalse(valid_inputs(bad))
        with self.assertRaises(ValueError):
            a.queue(dict(op="team", id=packet["id"], data="a"*20001))
        a.queue(dict(op="team", id=packet["id"], data="a"*20000))
        b.receive(a.heartbeat())
        self.assertEqual(b.inbox[0]["op"], "team")

    def test_reject_malformed_and_unpaired_events(self):
        a, b = self.clients
        request = dict(op="invite", id="b"*64, data="")
        with self.assertRaises(ValueError):
            a.queue(request)
        self.pair()
        for bad in (dict(request, save={}), dict(request, op="approve"), dict(request, op=[]),
                    dict(request, op="offer", data="x"*12289), dict(request, op="commit"),
                    dict(request, id="b"), dict(request, data="junk")):
            with self.assertRaises(ValueError):
                a.queue(bad)
        packet = decode(self.key, a.heartbeat())
        b.receive(encode(self.key, dict(packet, event=2, trade=request)))
        self.assertFalse(b.inbox)

    def test_recover_at_counter_before_plaza_join(self):
        pending = "a"*64
        a = Presence(self.key, 1, "abc", pending)
        b = Presence(self.key, 2, "abc")
        b.receive(a.heartbeat())
        a.receive(b.heartbeat())
        b.receive(a.heartbeat())
        self.assertEqual(b.peer_pending, pending)
        self.assertIsNone(b.peer)
        receipt = dict(op="commit", id=pending, data="3"*64)
        b.queue(receipt)
        a.receive(b.heartbeat())
        a.receive(b.heartbeat())
        self.assertEqual(list(a.inbox), [receipt])
        b.receive(a.heartbeat())
        self.assertFalse(b.outbox)

    def test_only_automated_games_run_offscreen(self):
        from contextlib import nullcontext
        from pathlib import Path
        from union_room import run_seat

        for interactive, single in ((True, True), (True, False), (False, False)):
            with self.subTest(interactive=interactive, single=single), \
                    patch("union_room.private_bridge", return_value=nullcontext({"KANTO_UNION_ADDR": "local"})), \
                    patch("union_room.run_love") as launch:
                run_seat(1, "broker", Path("river"), "love", None, interactive, Path("exchange"),
                         single, "play" if interactive else "recover")
                self.assertEqual(launch.call_args.kwargs.get("POKEPORT_BACKGROUND") == "1", not interactive)

    def test_trainer_refresh_preserves_existing_saves(self):
        from contextlib import ExitStack
        from pathlib import Path
        import tempfile
        from union_room import install_trainer, COMPONENTS, RECEIPT

        with tempfile.TemporaryDirectory() as tmp:
            source = Path(tmp) / "dev"
            for part in COMPONENTS:
                (source / part).mkdir(parents=True)
            (source / RECEIPT).write_text("v1")
            with ExitStack() as stack:
                dest = install_trainer(stack, source, 1, True)
                (dest / "saves").mkdir()
                (dest / "saves/slot").write_text("traded")
            (source / RECEIPT).write_text("v2")
            with ExitStack() as stack:
                again = install_trainer(stack, source, 1, True)
                self.assertEqual(again, dest)
                self.assertEqual((again / RECEIPT).read_text(), "v2")
                self.assertEqual((again / "saves/slot").read_text(), "traded")
