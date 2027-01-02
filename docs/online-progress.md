# DriftLine online mode: progress

Read this first in a new session. Source plan: `docs/DRIFTLINE_Online_Plan.pdf` (Plan 2.0, 26 Dec 2026). Task text: build online play for $0, WLAN first, then internet, then boards.

## Decisions

- Service: Cloudflare Workers + Durable Objects on the free plan. One Durable Object per room. Plan also named Supabase; it is **not** used. Guest identity is a pass signed by the Worker with a Worker secret (never in the repo or APK). Boards use the Durable Object SQLite storage.
- Free limits (Cloudflare docs, looked up in this session; check again before launch): Workers Free 100,000 requests/day; Durable Objects Free 100,000 requests/day, 5 GB storage in total, 1 GB per object, only SQLite-backed objects; limits reset 00:00 UTC; over the limit calls fail with an error and are **not** billed (no card means nothing to charge). Incoming WebSocket messages count 20:1 as requests, outgoing are free. At 15 states/s a 6-player 3-minute race is about 16,200 messages = about 810 requests, so about 120 full races a day. Whether a card is asked at sign-up was not confirmed in the docs; the user must check at sign-up.
- Topology: star. Every client talks to one **authority**: the host phone for WLAN (ENet/UDP), the Durable Object for internet (WebSocket over wss). The client code and the message format are the same for both. The host phone is also a client, over an in-process link.
- Messages: one byte type, then JSON (control) or a packed binary block (car states). Same bytes on ENet and WebSocket.
- Own car is simulated on the owner's phone and sent 15 times a second; others are shown with `CarController.show_pose` (the replay's pose function), moved on by message age, blended in.
- AI seats: simulated by the room owner's phone and sent as extra states with seat numbers 100 and up.
- Fair play: the referee (GDScript on the host, JS in the Durable Object) checks speed, jumps, clock drift, checkpoint order and finish time; three strikes in 60 s make a result Unverified (no pay). Same example file `data/net_cases.json` tests both.
- Online rewards: each race pays once (race id kept in the profile), half purse, at most 10 paid races a day.
- No pause online; Speedbreaker and Engine.time_scale effects off in online races.

## Differences between the plan and the game now

- The plan says 40 routes / 225 boards; read counts from data, not from the plan.
- The plan says Supabase for names, boards, sign-in. Replaced by Durable Object storage and a signed guest pass (no second account).
- The ranked ruleset (`Ruleset.spec_car`, SYS-08) already gives equal Sport cars: Quick match uses it.
- Plan says `Season` and weather are drawn by the server: the room draws once with the odds in `data/net.json` and sends them in the race spec.

## Steps

| Step | What | Status |
| --- | --- | --- |
| 1 | Shared race system (codec, clock, remote cars, referee, race hooks, results) | done and tested headless (two real game copies over ENet) |
| 2 | WLAN races (beacon, host, join, ready, race, rematch) | built; two headless copies race on one PC; phones not tested |
| 3 | Internet races (Worker + Durable Object, quick match, room codes) | built; two headless game copies race through a local stand-in server (`backend/relay/dev-server.js`); **not yet connected through the real Cloudflare service** |
| 4 | Leaderboards, time trial boards, cloud pieces | not built (see Open items) |

## Log

(newest last)
- Session 1: read plan, chose Cloudflare (see Decisions). Wrote `data/net.json`, `scripts/net/` codec, blend, names, referee, link base classes, loopback hub, client; tests in `tests/net/` (10 pass, delay 120 ms + 3% loss, drop, owner leaving, garbage bytes, cheater, version refusal). Blend lesson: exponential lerp to a moving target lags by speed x time constant; blend an offset that fades instead.
- Session 1 (cont.): ENet server/client links, UDP beacon, `NetHost`, `NetSession`, `NetRace` (hooks in `race_director.gd`, `net` is null offline), `NetResults` (pay once, 10 a day, half purse), OnlineScreen rebuilt (home, host, join, lobby), `main.gd` loads the race from the room's spec. `tools/net_probe.gd` = room flow only; `-- online_role=host|join bot=1 route=city:downtown_loop laps=1` = full race between two game copies (run host first, guest 6 s later; guest process does not quit by itself). Result of the last run: both loaded the same route, host 1st 0:52.2, guest 2nd 0:53.0, same order on both.
- Not done in step 2: Drift Battle mode online (the director has no timed drift mode yet; the screen offers Circuit and Sprint only when a session exists), contact between cars is on-request only (default off, 3 s grace), AI hand-over when the room owner leaves, remote cars hide instead of fading, name tags of remote cars use the director's usual tag, sprint grid is 4 places.
- Phone-only risks for WLAN: UDP broadcast may be hidden by some routers/phones (the 4-letter code then works if both are on the same /16); Android may need CHANGE_WIFI_MULTICAST_STATE/ACCESS_WIFI_STATE (added to export preset in session 1).
- Session 2 (internet): JS port of the referee in `backend/relay/src/` (codec, names, referee with a `quick` mode: everyone counts as ready, the room starts when full or after `ai_fill_wait_ms`), Worker in `src/index.js` with `/status`, `/guest` (HMAC pass, secret `PASS_SECRET`), `/quick`, `/ws/<CODE>`; `Room` and `Lobby` Durable Objects. Game side: `NetWsClient`, `NetSession` internet flows (`_sign_in`, `host_internet`, `join_internet`, `quick_match`), OnlineScreen has a Same Wi-Fi / Internet switch and a Quick match button. Route and car data for the Worker is exported by `tools/export_net_data.tscn` into `backend/relay/src/data/`.
- Session 2 (tests): `node --test test/*.test.js` in `backend/relay` (6 pass); `tests/net/test_net_core.gd` (10) and `tests/net/test_net_pay.gd` (4, pay once, daily limit, save round trip). Local run: `cd backend/relay && QUICK_LAPS=1 node dev-server.js 8787`, then two copies of `godot --headless --path . -- online_role=quick bot=1 server=ws://127.0.0.1:8787`. Result: both found the same room, AI filled after 20 s, one lap raced, both humans finished verified, same results. A copy killed mid-race: the other finished, the leaver is listed as left.
- Engine quirk found: the first HTTPRequest of a run can end at once with result 13 (timeout) after about 3 ms; `NetSession._http` retries once.
- Not tested: high delay and loss between two real processes (covered only by the loopback tests: 120 ms delay, 3% loss), real phones, the real Cloudflare service, wss/TLS on Android.

## Open items

- Internet play must be checked on the real service: see `docs/online-setup.md` (account, secret, deploy, `server_url` in `data/net.json`, two-phone checklist).
- Step 4 not built: leaderboards, time-trial boards, "Delete my online data". They need Durable Object storage and screens; build after the service is live so they can be tested for real.
- Drift Battle online, AI hand-over when the owner leaves, fading of remote cars, regions, per-IP rate limit in the Worker, shared `data/net_cases.json` for GD/JS parity, lobby and internet UI in `test_ui_audit`.
- Removing the dev print lines `ONLINE failed` / `ONLINE race_start` in `main.gd` `_online_probe` is optional (dev flag only).
- Session 2 (end): full suite 979 tests, 976 pass. Failing: "Picador is no better than the cheaper Vanguard" and the `test_save_seal` autoload check (7 logic scripts name an autoload; both were failing before online work). A third failure (the Online preview "Start" button was re-enabled by the new lobby code) was fixed after that run and its test file passes alone. Release APK built to `Desktop/DRIFTLINE.apk` (versionCode 4, 0.9.5; permissions INTERNET, ACCESS_NETWORK_STATE, ACCESS_WIFI_STATE, CHANGE_WIFI_MULTICAST_STATE). Phones not tested.
- Session 2 (live): user deployed the Worker; `server_url` set in `data/net.json`; `PASS_SECRET` set. Two headless copies quick-matched through the real service and finished with the same verified results. Fixed on the way: finish distance counted laps twice and left AI unclamped (both referees); a saved guest pass the server rejects is now dropped so the next try signs in again. Still open: two-phone test (same Wi-Fi, and one on mobile data).
