# 0046 — An opt-in public robot library on Supabase, without accounts

- Status: accepted
- Partially superseded by [0047](0047-robot-lineup-shells-and-desk-servos.md) for empty content in the unconfigured Library tab.
- Library navigation and the always-confirm copy rule are superseded by [0050](0050-robot-library-discovery.md).
- Date: 2026-12-02
- Implements: the owner's robot library request of 2026-12-02 (decisions 1–13 and accepted defaults, task `task_2f50183c93c2`): learners share robots they built and ran, and the Load window opens on a public library.
- Partially supersedes: [0023](0023-bounded-learning-vm-and-dc-hardware.md), only the sentence holding "server galleries, accounts and community moderation" behind the #33 roadmap gates, and the matching stance in [LEARNING_STAGES](../LEARNING_STAGES.md) ("Authoring and sharing") and [POLICIES](../POLICIES.md). The learner VM, motors, declarative tasks, local challenge files and the absence of analytics remain accepted.
- Extends: 0002 (the shared payload is the graph-authoritative `ssok-project` v1 document), 0016 (clipboard), 0026 (device-local preferences live outside projects) and 0043 (the Lab Help menu still opens the same window, now named Load).

## Context

Projects were local files with JSON export and import. Learners asked to see and reuse other
people's robots, and the owner chose a small public library. The app is used offline in schools,
on the Web without threads, and by children, so the feature must not change what happens when it
is unused, must not ask for personal data, and must not let shared code run on its own.

## Decision

- **Offline stays the default.** The library is configured by two project settings,
  `ssok/library/supabase_url` and `ssok/library/anon_key`. Empty settings disable it: the Load
  window opens on My robots and the Library tab says it is not set up. A configured app contacts
  Supabase only when the Library tab is shown, or when a learner shares, likes, reports, deletes or
  follows a share link. A service or secret key in the setting disables the feature.
  Amended 2026-12-02 (owner): the repository now carries the owner's project URL and its
  publishable key. Test scripts (`--script`), CI browser routes (`ssok_verify`, `ssok_workshop`,
  `ssok_library=0`) and `SSOK_LIBRARY=off` keep the library offline, so tests and CI never contact
  the server; `tools/library/live_check.gd -- --live` is the explicit online check.
- **No accounts.** Writes use Supabase anonymous sign-in, created on the first share, like or
  report; browsing uses the public anon key and creates nothing. The learner types only a nickname.
  The refresh token, nickname and local-copy origins live in `user://library_session.cfg`, outside
  projects. Losing that file loses delete rights; the UI says so. There is no e-mail, OAuth,
  profile page, follower list or analytics.
- **Fully public, moderated by limits and reports.** Shared robots are visible immediately.
  Titles (40) and nicknames (20) are checked against a banned-word list and an e-mail/phone-number
  rule, first in the client and then by a database trigger. Each user can report a robot once; at
  the configurable threshold (default 3) it is hidden from everyone but its owner. Each user can
  like a robot once. A user uploads at most 10 robots per 24 hours. The administrator deletes
  through the Supabase dashboard. Row-level security lets anyone read visible rows and lets users
  insert and delete only their own rows; there is no update path.
- **Payload.** A robot row stores the unchanged `ssok-project` v1 document plus a 480×270 WebP
  (PNG fallback) thumbnail in a public bucket under the uploader's id. The server enforces the
  limits of `ProjectStore`: 512 KB document, 64 KB source, exact envelope keys, format and version,
  and a non-empty graph. The client still validates every download with `ProjectStore.parse`
  and the part catalog before anything is loaded.
- **Only run robots are shared.** Sharing is enabled when the current workspace key equals the key
  of a run that ended without an error in this session: a program that finished, a program that
  ran for at least a second before Stop, a stage goal met without an error, or at least a second
  of manual driving. The thumbnail is captured from that run's viewport (interface hidden for one
  frame) and can be retaken in the share form. This check is client-side by decision.
- **Loading is a confirmed copy.** "Load a copy" asks before replacing the workbench, saves a local
  copy in My robots with the original author and share code, and never runs code; the learner
  presses Run as for any imported project. Sharing a loaded copy records it as a remix
  (`parent_id`), and the library links remixes and their parent both ways.
- **Own robots are deleted, not edited.** An edit is a new upload.
- **Window and entry points.** The Projects window is renamed Load (불러오기) with tabs Library,
  My robots and Code · JSON; the library tab opens first when configured. The header button,
  Lab/stage Help entries and Ctrl+S (which opens My robots) lead to it. Sharing starts from My
  robots or from the run-finished screen: the stage result card, or a new Lab card after a clean
  program finishes.
- **Library features.** Thumbnail cards (title, nickname, date, tags, likes), newest or popular
  order, title/nickname search, a tag filter, remix lineage, automatic tags derived from catalog
  part ids (wheels, legs, arm, sensors, lights, gears, micro:bit, Arduino) and one to three tags
  chosen from a fixed list (racing, carrying, dancing, mission, free play, pushing, art). There are
  no free-text tags.
- **Share codes and links.** Each robot gets a six-character code from an alphabet without 0, O, 1
  or I, shown as `K7Q-29M`. The Library tab has "Load by code". Copy puts the code and a link on
  the clipboard. Links go to `ssok/library/share_link_base` + code; the web build reads `?r=CODE`,
  opens the Lab, shows that robot and asks before loading it. Amended 2026-12-02 (owner): the
  card page is a Vercel function (`share/`, `/r/CODE`) instead of a Supabase Edge Function, which
  is removed. It redirects browsers to the web build and gives link-preview crawlers an Open
  Graph/Twitter card (title, nickname, thumbnail), reading Supabase with the publishable key.
  Until it is deployed and `share_link_base` is set, links point straight at the web build
  (`?r=CODE`), which opens but shows no preview card.
- **Transport.** Plain `HTTPRequest` against Supabase REST, Storage and Auth, so the same code
  runs in the no-threads Web export; no SDK and no threads. Request builders are pure and the
  transport is replaceable for tests.

## Consequences

- Supabase rewrites `text/html` from Edge Functions to `text/plain` on the shared `supabase.co`
  domain, so the card page runs on Vercel's free functions. The Discord/X unfurl itself is
  verified only after the owner deploys it.
- Anonymous sign-in has per-IP rate limits; a classroom behind one address may need a higher limit.
- The "ran without errors" rule can be bypassed by a modified client. The server still enforces
  validity, size, words, rate and ownership; reports and the dashboard handle the rest.
- The banned-word list is a small, substring-based list, not a moderation system. It is kept in
  `assets/policies/library_banned_words.json` and in the migration, and a test compares them.
- The library depends on a personal free Supabase project that can pause when idle; the app then
  reports a connection error and all local features keep working.
- CI browser gates open the Load window through the header and expect My robots first. They stay
  valid because their routes keep the library offline even in a configured build.
- PostgREST on the hosted project did not resolve the constraint-name hint for the parent embed;
  the client embeds by column (`parent:parent_id(...)`).
- In the Web export the browser decompresses fetch responses itself, and Godot's `HTTPRequest`
  then fails to gunzip them again (`stream_peer_gzip`), so library requests set
  `accept_gzip = false`. Found on the branch preview, not by desktop tests.

## Verification

`tests/library_check.gd` (codes, tags, rules, configuration and request building over a mocked
transport), `tests/library_ui_check.gd` (the Load window, code lookup, confirmed copy, share gate,
upload, delete confirmation and offline fallback), `tests/localization_check.gd` (new strings in
three catalogs), `supabase/tests/library_migration_check.mjs` (the migration and its RLS on
PGlite with stub auth/storage), `share/test/*.mjs` (card page and handler, local HTTP server) and,
against the owner's project, `tools/library/live_check.gd -- --live` plus CORS preflights with
`Origin: https://bum-boo.github.io`, and `--card-url https://ssok-share.vercel.app` against the
deployed card page (crawler HTML with the real thumbnail, browser redirect). The unfurl inside the
Discord client itself remains unverified.
