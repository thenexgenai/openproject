# Local Development Setup (Docker)

The fastest path to run your fork locally is OpenProject's all-in-one
Docker image, rebuilt from your fork's `Dockerfile`.

## Prerequisites
- Docker 24+ and Docker Compose v2
- 8 GB RAM free
- Ports 8080 (web) and 5432 (postgres) available

## Option A — Run upstream image, bind-mount your assets (fastest iteration)

Good for testing branded assets without rebuilding.

```bash
cd openproject
cp docker-compose.override.example.yml docker-compose.override.yml

docker compose up -d
# Wait ~90s for first boot (DB migrations + seed)
open http://localhost:8080
# Default admin: admin / admin (you'll be forced to change)
```

Log in as admin → **Administration → Design → Custom styles** → upload your
logo, favicon, colors. Done.

## Option B — Build your fork as a container (what you'd ship)

```bash
cd openproject
docker build -f docker/prod/Dockerfile -t yourbrand/app:dev .
# Takes 15–30 min the first time (Ruby gems + frontend build).
```

Then run with an override compose file that uses your image:

```yaml
# docker-compose.yourbrand.yml
services:
  web:
    image: yourbrand/app:dev
    environment:
      OPENPROJECT_APP__TITLE: "YourBrand"
      OPENPROJECT_WELCOME__TITLE: "Welcome to YourBrand"
      OPENPROJECT_HOST__NAME: "localhost:8080"
      OPENPROJECT_HTTPS: "false"
      OPENPROJECT_SECRET_KEY_BASE: "change-me-to-random-64-chars"
    ports: ["8080:8080"]
    depends_on: [db]
  db:
    image: postgres:16
    environment:
      POSTGRES_USER: openproject
      POSTGRES_PASSWORD: openproject
      POSTGRES_DB: openproject
    volumes: [pgdata:/var/lib/postgresql/data]

volumes:
  pgdata:
```

```bash
docker compose -f docker-compose.yourbrand.yml up -d
```

## Option C — Native Ruby dev (for code changes)

Only if you plan to modify Ruby/TS source.

```bash
# Install dependencies with rbenv or asdf (see .ruby-version)
bundle install
npm install --prefix frontend

# Start services
docker compose up -d db cache
bundle exec rails db:create db:migrate db:seed
bundle exec rails server
# In another terminal:
npm run serve --prefix frontend
```

See `AGENTS.md` in the repo root for the upstream project's current
contributor conventions.

## Useful commands

```bash
# Shell into running container
docker compose exec web bash

# Rails console
docker compose exec web bundle exec rails console

# View logs
docker compose logs -f web

# Reset database (destroys data!)
docker compose down -v
docker compose up -d
```

## Environment variables cheat-sheet

Any setting in `config/constants/settings/definition.rb` becomes an env var
by uppercasing and prefixing with `OPENPROJECT_`, using `__` for dots:

| Setting key | Env var |
|---|---|
| `app_title` | `OPENPROJECT_APP__TITLE` |
| `host_name` | `OPENPROJECT_HOST__NAME` |
| `mail_from` | `OPENPROJECT_MAIL__FROM` |
| `protocol` | `OPENPROJECT_PROTOCOL` (http/https) |
| `secret_key_base` | `OPENPROJECT_SECRET_KEY_BASE` |

## Production deploy targets (later)
- **Docker Compose on a VPS** — simplest; covered above
- **Kubernetes** — OpenProject publishes a Helm chart you can fork
- **Railway / Render / Fly.io** — works with the Dockerfile out of the box
- **Kamal** — good match for a single-VPS SaaS launch
