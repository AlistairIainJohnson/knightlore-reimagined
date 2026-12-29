# Shared Global Leaderboard Backend (Cloudflare Worker + KV)

Static GitHub Pages hosting cannot store shared state across different visitors, so this lightweight Cloudflare Worker provides a free-tier, CORS-enabled REST endpoint for **Knight Lore Reimagined**.

## Deploy Steps
1. Authenticate Wrangler:
   ```bash
   npx wrangler login
   ```
2. Create the KV namespace and copy the returned `id` into `wrangler.toml`:
   ```bash
   npx wrangler kv namespace create KNIGHTLORE_LEADERBOARD_KV --config backend/cloudflare_worker/wrangler.toml
   ```
3. Deploy the Worker:
   ```bash
   npx wrangler deploy --config backend/cloudflare_worker/wrangler.toml
   ```
4. The deployed URL (`https://knightlore-leaderboard.reimagined-games.workers.dev/leaderboard`) is configured in `core/net/kl_leaderboard_client.gd` (`DEFAULT_ENDPOINT_URL`) and can be overridden via `KNIGHTLORE_LEADERBOARD_URL`.
5. Set an admin secret for `DELETE /leaderboard` and `GET /leaderboard?includeIp=1` moderation without committing any key:
   ```bash
   npx wrangler secret put ADMIN_TOKEN --config backend/cloudflare_worker/wrangler.toml
   ```
