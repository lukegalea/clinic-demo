# Resume — roster demo deploy + OL purposes (2026-11-07)

State of the programme after this session's steps (plan: OL 0.2.2 purposes →
ash_planning DSL doc → clinic roster branch → Dockerfile MiniZinc → fly deploy
→ DEMO.md).

## Landed

1. **ash_open_lineage 0.2.2** — merged as `c35de0bc` (PR #8). Snapshot facet
   purposes read `config :ash_open_lineage, :extra_snapshot_purposes` at call
   time; anything not listed still raises; 88 tests green; iron-laws clean.
2. **ash_planning `docs/DSL.md`** — merged as `4d7b3c1` (PR #2): the settled
   deferred-DSL shape (binding + the nine combinators, one declaration →
   three artifacts, DMN/ash_rules/`.mzn` ownership split).
3. **Clinic roster branch** — PR #28 (squash `9afa6e6`) + PR #29 (squash
   `41c59ac`) on main: `/roster` surface (RosterGantt mermaid gantt, the
   plan-a-week report, Shifts with `clinician_label`, read-only Candidates),
   `Run.plan_week` generic action, loadMermaid IIFE wiring, planning seed in
   `mix seed`, OL 0.2.2 pin + clinic purposes config, quarantine comments,
   Dockerfile MiniZinc, and the master-detail license-bounds fix.
4. **Docker image** — builds locally; runtime `minizinc --version` → 2.10.1;
   `prlimit` at `/usr/bin/prlimit`.
5. **Fly deploy** — `clinic-demo-lg` live at `41c59ac`; `/health` → `ok`;
   machine minizinc 2.10.1 verified via ssh console; **seed completed**
   (terminal line `Value projection: folded 0 remaining value events`);
   planning models bound on the deployed DB (`weekly_roster v1`,
   `mobile_visits v1`, 9 shift templates, 4 places, clinic_van v1); machine
   autostop restored to the stop posture.
6. **Gate password rotation + `main` deploy (2026-11-29)** — `DEMO_GATE_PASSWORD`
   set to a fresh generated value, recorded only in the gitignored `.dev-access`
   (never in a transcript or git); gate POST verified new → `302`, burned
   placeholder → `401`. `clinic-demo-lg` redeployed as v19 at `4931fee` with
   the 10 pending migrations applied (`schema_migrations` →
   `30|20261121085904`); `/health` → `ok`; `/roster` renders behind the new
   password. Build fix rode along: Debian's npm 9.2 cannot parse the assets
   lockfile (pinned `file:` a2ui tarballs under `overrides` — it fails `npm ci`
   with a misleading "no package-lock.json"), so the builder upgrades to
   pinned npm 10.9.2 with `hash -r` (the chained RUN's shell otherwise kept
   resolving 9.2).

## Open items

1. **Browser walkthrough on fly — partially cleared.** `/roster` rendered on
   2026-11-29 behind the rotated gate password (Landed 6); the detailed pass —
   gantt SVG, tables, the report's Run button — has not been itemized yet.
   The local `mix phx.server` pass (plan
   Verification 3) was also skipped; the surface is proven by the
   surface-contract tests, the diagram-load tests, and a green prod build —
   **those are not UI verification**.
2. Repo CI baseline is red on four checks (`mix credo --strict`, `mix
   dialyzer`, `visual regression suite`, and `mix test`'s documented revenue
   flake) — pre-existing since the Phase-5 main push (run 42314902735), not
   introduced by this work; `mix format` was broken by the roster branch and
   is fixed on main. The branch's own files are credo/dialyzer-clean; local
   `mix precommit` on the merge commit: 550/551, sole failure the documented
   revenue flake.
3. **OL purposes fix on fly — pending its live test.** `fly logs` and the
   seed log contain **zero** `invalid snapshot purpose` warnings, but no
   solve has run on fly yet (snapshots emit on solve/prepare). The demo's
   first "Plan a week" is the fix's live proof.

## Procedure notes for the next session

* Seed as `nobody`, not root: the planning merge is what first shipped
  `solverl`/erlexec in the image, and erlexec's `exec-port` refuses to run as
  root (exit 4, `Not allowed to run as root without setting effective user`).
  The app itself runs as `nobody` and is unaffected. Working launch:
  `fly ssh console -a clinic-demo-lg -C "su -s /bin/sh nobody -p -c 'setsid
  nohup /app/bin/clinic_demo eval ClinicDemo.Release.seed\(\) > /tmp/seed.log
  2>&1 < /dev/null &'"` — autostop OFF first, restored after the folded line.
* `gh pr checks --watch | tail -N` truncates the check list — the full list
  matters; #28 was merged with five red checks hiding below the fold.
* The formatter needs the compiled plugins to settle DSL files: run
  `mix format` twice after adding a2ui surfaces, then `--check-formatted`.
* The MiniZinc bundle unpacks to `MiniZincIDE-2.10.1-x86_64-linux-gnu/` (no
  `bundled` infix), and the esbuild entry it needs is
  `assets/js/ash_a2ui_mermaid.js`.
