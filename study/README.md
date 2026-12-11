# Study infrastructure

Survey collection and analysis for the psilomethoxin/psilocybin cross-over study. Protocol and consent text are in `content/docs/psychoactive/psilomethoxin/study.md`.

```
schema/questionnaire.json   single source of truth for questions, levels and substances
schema/gen-migration.mjs    generates worker/migrations/0002_questionnaires.sql from it
worker/                     Cloudflare Worker (forms, token links) and D1 migrations
bin/                        snapshot, email-participants, purge
analysis/                   R: randomization, simulation, analysis (renv project)
```

Data lives in a D1 database named `study`. It never lives in this repo: `npm run build` fails if data files are tracked.

## First deploy

From `worker/`:

1. `npx wrangler login`
2. `npx wrangler d1 create study`, then paste the `database_id` into `wrangler.toml`
3. `npx wrangler d1 migrations apply study --remote`
4. Create a Turnstile widget for the hostname in `wrangler.toml`, put its site key in `[vars]`, then `npx wrangler secret put TURNSTILE_SECRET`
5. `npx wrangler deploy`

Email settings go in `~/.config/psilo-study/email` (mode 600) as `SMTP_USER=`, `SMTP_PASSWORD=` and `FROM=` lines.

## Running a cohort

All commands take `--local` (or `STUDY_D1_TARGET=--local`) to use the local D1 database instead of the live one.

1. Participants register at `/intake`.
2. Snapshot, randomize, and apply (from `analysis/`):
   ```
   ../bin/snapshot
   R --no-save -f randomize.R --args ~/study-snapshots/latest.sqlite 1 /tmp/assign.sql
   (cd ../worker && npx wrangler d1 execute study --remote --file=/tmp/assign.sql)
   ```
3. After each soundbath, `bin/email-participants 1 soundbath/1` (then `soundbath/2`, then `final`). `--dry-run` lists recipients without sending.
4. Analyze (from `analysis/anal/`): `bin/purge opt-outs`, then `STUDY_DB=$(readlink -f ~/study-snapshots/latest.sqlite)` after a fresh `bin/snapshot`, then `R --no-save -f main2.R`.
5. Within one month after data collection ends: `bin/purge identities` and delete old snapshots.

## Simulation

```
R --no-save -f sim/simulate.R --args /tmp/sim.sqlite 20 -1
STUDY_DB=/tmp/sim.sqlite R --no-save -f anal/main2.R
```

The last argument is the InsightThreshold: negative is easy to discriminate, positive is hard.

## Changing the questionnaire

Before the first deploy, edit `schema/questionnaire.json` and run `npm run gen:schema` in `worker/`. After data exists, write a new migration by hand instead.
