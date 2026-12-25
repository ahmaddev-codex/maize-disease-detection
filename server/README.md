# MaizeGuard server

A small Cloudflare Worker that holds the Groq and YarnGPT keys, so the app has none.

- `POST /advice` `{classId, variety?, language}` → `{text, model}`
- `POST /speech` `{text, language}` → MP3

The app never sends a prompt; the Worker writes it from fixed lists. Answers are cached for 90 days, each address is rate limited, and `DAILY_LIMIT` in `wrangler.toml` caps paid calls per day (approximate). Also set a spending limit in the Groq and YarnGPT accounts.

## Deploy

```bash
cd server
npx wrangler login
npx wrangler kv namespace create CACHE      # paste the id into wrangler.toml
npx wrangler secret put GROQ_API_KEY
npx wrangler secret put YARNGPT_API_KEY
npx wrangler deploy                         # prints the address
```

The app uses our live address by default (`mobile/lib/config/app_env.dart`). For another server, put its address in `mobile/.env.json` as `API_BASE_URL`, then build the app.

## Local

Put both keys in `server/.dev.vars` (git-ignored, `NAME=value` per line), then `npx wrangler dev`. Tests: `node --test`.
