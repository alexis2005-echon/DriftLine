# Online play: what you must set up

Races on the same Wi-Fi need nothing. They work from the first install.

Races over the internet need one small free service that you create yourself. The game never holds a password or key for it. This file lists every step. Nothing here costs money. I did not create any account, and I did not deploy anything.

**Status:** the Worker is deployed at `driftline-relay.alexisechon2005.workers.dev`, and two headless game copies on one PC finished a quick-match race through it. It has **not** been tried on phones or on mobile data. Do not treat it as working there until the checklist at the end passes.

## 1. Account

1. Go to https://dash.cloudflare.com/sign-up and make a free account with your email.
2. Check what the sign-up asks for. If it asks for a card, stop and tell me. The Workers Free plan is meant to need none, but I could not confirm that from the docs.
3. Do not open "Workers Paid", and do not enable anything that says "billing".

## 2. Install the tools (once)

You need Node.js 20 or newer (https://nodejs.org).

```
cd backend/relay
npm install
npx wrangler login
```

`wrangler login` opens a browser for you to allow access. It stores a token on your PC, outside the project.

## 3. Set the one secret

The Worker signs guest passes with a secret. Make up a long random text and store it in Cloudflare. It never goes in the repo or the APK.

```
npx wrangler secret put PASS_SECRET
```

Type `PASS_SECRET` exactly as shown. Paste the random text only at the `Enter a secret value` prompt: text put in place of `PASS_SECRET` becomes a secret *name*, which is visible, and sign-in fails with error 500. Keep a copy in your password manager. If you change it later, every guest simply gets a new pass.

## 4. Deploy

```
npx wrangler deploy
```

It prints a URL like `https://driftline-relay.<your-name>.workers.dev`. Test it in a browser: `<url>/status` must show `{"open":true,...}`.

## 5. Tell the game the address

Open `data/net.json` and set:

```
"server_url": "wss://driftline-relay.<your-name>.workers.dev"
```

Use `wss://` (encrypted), never `ws://`. Then build the game again. Until `server_url` is set the Internet tab says "Internet races are not set up yet".

## 6. When race data changes

The Worker keeps its own copy of the route lengths and car speeds for the fair-play checks. After you change maps, cars or physics:

```
godot --headless --path . res://tools/export_net_data.tscn
cd backend/relay && npx wrangler deploy
```

The tool prints a new "online hash". Players on an older build then cannot join newer rooms and see "Update the game to race online". That is intended.

## 7. Controls you can use later (in `backend/relay/wrangler.toml`)

- `ONLINE_OPEN = "0"` closes online play with a polite message. Deploy again to apply.
- `MIN_APP = "1.2.3"` makes older game versions show "Update the game to race online".
- `STATUS_MESSAGE` is the text players see when online is closed.

## Free limits (Cloudflare docs, checked in this session; look again before launch)

- 100,000 Worker requests per day and 100,000 Durable Object requests per day.
- 5 GB Durable Object storage in total, 1 GB per object. Only SQLite-backed objects exist on the free plan; this project uses those.
- Limits reset at 00:00 UTC.
- Over a limit, calls fail with an error. They are not billed. The game then shows "Online play is full or resting for now" and keeps all offline modes.
- Incoming WebSocket messages count 20 to 1 as requests; outgoing ones are free. At 15 states a second, a full 6-player 3-minute race is about 810 requests, so roughly 120 full races a day in total for all players.
- Concurrent players have no hard cap on the free plan, but the daily request count is the real ceiling.

## Test on two phones

Install the release APK on both. Both need "Online" reachable from the main menu.

Same Wi-Fi:
1. Both phones on the same Wi-Fi. Turn mobile data off on both if you want a pure test.
2. Phone A: Online, Same Wi-Fi, Host a room, pick Circuit, leave defaults.
3. Phone B: Online, Same Wi-Fi, Join. Phone A's room should appear within a few seconds. If not, type the 4-character code shown on A.
4. Both press Ready. A presses Start. Both see the same route, weather and countdown.
5. Finish the race. Both see the same order. Press Rematch on A, then Ready on B.
6. During a race on A, switch to another app for 5 seconds and come back: the race must go on. Leave for more than 10 seconds: the race ends for A only.
7. Turn Wi-Fi off on B for 5 seconds during a race and back on: B should rejoin. Turn off for 20 seconds: B drops out, A finishes.

Internet, one phone on mobile data:
1. Phone A on Wi-Fi, phone B on mobile data only (Wi-Fi off).
2. Both: Online, Internet. Phone A: Host a room and read out the code. Phone B: Join with the code.
3. Also try Quick match on both at once; AI cars fill empty places after about 20 seconds.
4. Race to the end, check the order matches, check pay once (the garage balance rises by half a normal purse, and a rematch with the same race id does not pay twice).
5. Try the service being off: set `ONLINE_OPEN = "0"`, deploy, and check the message. Offline modes must still work.
