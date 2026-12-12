# Geowiki

A Rails 8.1 application with Ruby 4.0.10, Bootstrap 5.3.9, and PostgreSQL.

This project is meant to run **only in Docker**. You do not need Ruby, Bundler, or PostgreSQL installed on your host. The Ruby version in the `Dockerfile`, `Gemfile`, and `.ruby-version` files keeps the image, Bundler, and CI in sync—not for local Ruby installs.

## Requirements

- Docker
- Docker Compose

## Getting Started

### Development

1. Build and start the containers:
```bash
docker-compose up --build
```

2. Set up the database (in a new terminal):
```bash
docker-compose exec web rails db:create db:migrate
```

3. Access the application at http://localhost:3000

### Running Commands

All Rails commands should be run through Docker:

```bash
# Run migrations
docker-compose exec web rails db:migrate

# Run console
docker-compose exec web rails console

# Run tests
docker-compose run --rm test

# Run a specific rake task
docker-compose exec web rails db:seed
```

### Testing

Run the test suite:
```bash
docker-compose run --rm test
```

## Docker Services

- **web**: Rails application server (port 3000)
- **db**: PostgreSQL 18 database (port 5432). The data volume is mounted at `/var/lib/postgresql`, which is where the official Postgres 18 image stores `/var/lib/postgresql/18/docker`. A volume created with the older `/var/lib/postgresql/data` mount will not start under this image; dump it, remove that volume, and restore into a new one.
- **test**: Test runner service

## Deployment

The application includes GitHub Actions workflow that automatically builds and pushes Docker images to GitHub Container Registry when you push a tag:

```bash
git tag v1.0.0
git push origin v1.0.0
```

The Docker image will be available at `ghcr.io/<username>/pdxhackerspace-geowiki`.

## Feature export

`GET /features.json` returns every map, every room with its rectangle, and
every resource that is not admin-only (nor below an admin-only one), with
its map positions. It needs no login. geowiki2rag reads it to build the
location registry for the hackerspace RAG pipeline; `format_version` changes
if its shape does.

## Authentication

The application supports OpenID Connect login through Authentik, plus optional local accounts defined in the environment. Restart the app after changing these variables.

### Authentik

Create a confidential OAuth2/OpenID provider in Authentik that uses the authorization code grant. Set the redirect URI to:

```text
https://<your-geowiki-host>/auth/authentik/callback
```

Assign the `openid`, `email`, and `profile` scopes. Authentik's default profile scope puts the user's group names in the `groups` claim of the userinfo response. If you return groups under a different claim, set `OIDC_GROUPS_CLAIM` to that name and include its scope in `OIDC_SCOPES`.

- `AUTHENTIK_CLIENT_ID`: OAuth2 client ID
- `AUTHENTIK_CLIENT_SECRET`: OAuth2 client secret
- `AUTHENTIK_SITE`: Authentik origin, for example `https://authentik.example.com`
- `OIDC_PROVIDER_NAME`: Name on the login button. The button reads `Login via <name>`. Defaults to `Authentik`.
- `OIDC_GROUPS_CLAIM`: Userinfo claim that lists group names. Defaults to `groups`.
- `OIDC_ADMIN_GROUP`: Authentik group whose members are admins
- `OIDC_USER_GROUP`: Authentik group whose members are normal users
- `OIDC_SCOPES`: Scopes to request. Defaults to `openid email profile`
- `OIDC_HOST`: Public origin of this app, such as `https://geowiki.example.com`, with no trailing path. Set this when a reverse proxy terminates TLS so the redirect URI is the public https URL.

Group names match exactly, after surrounding whitespace is removed. Members of the admin group can log in even when they are not in the user group. If `OIDC_USER_GROUP` is unset, anyone Authentik accepts can log in as a normal user. If `OIDC_ADMIN_GROUP` is unset, Authentik logins are not admins. Someone in neither configured group is refused. Each successful login refreshes admin status from the current groups.

When these client credentials are set, the login page is a form whose button says `Login via <OIDC_PROVIDER_NAME>`. The local email and password form is collapsed under **Or local login**. An Authentik email that matches an existing local account links that account instead of creating a second one.

### Local accounts

Local accounts stay available when Authentik is configured.

- `LOCAL_ADMIN_EMAIL`, `LOCAL_ADMIN_PASSWORD`, `LOCAL_ADMIN_NAME`: admin account, created on login
- `LOCAL_USER_EMAIL`, `LOCAL_USER_PASSWORD`, `LOCAL_USER_NAME`: normal account, created on login

Passwords are stored as bcrypt digests. Database accounts that already have a password can use the same form.

### User roles

- **Users**: Authenticated non-admin accounts
- **Admins**: `is_admin` from the Authentik admin group, or from the local admin account

Use `current_user.admin?` in controllers to check for admin status, or `require_admin!` to restrict access to admin-only actions.

## Maps

Maps are the core feature of Geowiki. Each map represents a visual document (floor plan, diagram, etc.) with associated metadata.

### Map Features

- **Name**: Required identifier for the map
- **Image**: Uploaded image file (PNG, JPEG, GIF, or WebP, max 10MB)
- **Slack Channel**: Optional Slack channel for discussions about this map
- **Parent Map**: Optional parent for hierarchical organization
- **Maintainers**: Users who can edit the map

### Permissions

- **Admins**: Can edit any map
- **Maintainers**: Can edit maps they are assigned to maintain
- **All users**: Can view all maps and create new maps

### Hierarchical Maps

Maps can be organized in a tree structure using parent/child relationships. This is useful for:
- Building floor plans with room detail maps
- Area overviews with zoomed sections
- Any hierarchical document structure

## Resources

Resources represent items, equipment, or locations that can be placed on maps.

### Resource Features

- **Name**: Required identifier for the resource
- **Internal/External**: Whether the resource is inside the facility or external
- **Source URLs**: One or more URLs linking to documentation, manuals, or related information
- **Map Locations**: One or more positions on maps (map + x,y coordinates)
- **Geographic Coordinates**: Latitude/longitude for external resources only

### Resource Types

| Type | Description |
|------|-------------|
| Internal | Resources located within the facility (no geo coordinates) |
| External | External resources that may have latitude/longitude coordinates |

### Map Locations

Resources can be placed on multiple maps with specific x,y coordinates. This allows:
- Tracking equipment across multiple floor plans
- Showing the same resource in overview and detail maps
- Documenting resource positions for reference

### Permissions

- **Admins**: Can create, edit, and delete resources
- **All users**: Can view resources and create new resources

## Technology Stack

- Rails 8.1.4.1
- Ruby 4.0.10 (in Docker)
- Bootstrap 5.3.9
- PostgreSQL
- Docker & Docker Compose
- OmniAuth with Authentik

