# myapp

A Ruby on Rails web application with user registration, login/logout, profile management, and document uploads (via Active Storage).

## Tech stack

- **Ruby** 2.7.8
- **Rails** 6.1.7
- **Database** PostgreSQL (via the `pg` gem)
- **App server** Puma
- **File storage** Active Storage

## Prerequisites

Make sure the following are installed locally:

- Ruby 2.7.8 (see [`.ruby-version`](.ruby-version)) — e.g. via `rbenv` or `rvm`
- Bundler — `gem install bundler`
- PostgreSQL running locally (default host `127.0.0.1`, port `5432`)
- Node.js (for asset compilation)

## Deployment

- **Local development** with Docker Compose and **production** on Kubernetes / AWS EKS: see [DEPLOY.md](DEPLOY.md).
- The instructions below cover running the app **directly on your machine** (without containers).

## Local deployment

### 1. Install dependencies

```bash
bundle install
```

### 2. Configure the database connection

The app reads Postgres connection settings from environment variables (see [`config/database.yml`](config/database.yml)). Defaults are used if unset:

| Variable     | Default          | Purpose            |
| ------------ | ---------------- | ------------------ |
| `PGHOST`     | `127.0.0.1`      | Database host      |
| `PGPORT`     | `5432`           | Database port      |
| `PGUSER`     | current OS user  | Database username  |
| `PGPASSWORD` | _(none)_         | Database password  |

Set them only if your local Postgres differs from the defaults, e.g.:

```bash
export PGUSER=postgres
export PGPASSWORD=yourpassword
```

### 3. Create and set up the database

```bash
bin/rails db:create       # creates myapp_development and myapp_test
bin/rails db:schema:load  # loads the schema from db/schema.rb
bin/rails db:seed         # optional: load seed data from db/seeds.rb
```

Or do it all in one step:

```bash
bin/rails db:setup
```

### 4. Start the server

```bash
bin/rails server
```

The app is now running at **http://localhost:3000**.

### Available routes

| Path         | Description                    |
| ------------ | ------------------------------ |
| `/`          | Home page                      |
| `/sign_up`   | Register a new account         |
| `/login`     | Log in                         |
| `/logout`    | Log out (DELETE)               |
| `/profile`   | View / edit your profile       |
| `/documents` | Upload / delete documents      |

## Viewing the data in the database

There are several ways to inspect the data stored in PostgreSQL.

### Option 1 — Rails console (recommended)

Query the data through Active Record:

```bash
bin/rails console
```

```ruby
User.count                # number of users
User.all                  # list all users
User.first                # inspect the first record
User.pluck(:email, :full_name)

# Active Storage (uploaded documents)
ActiveStorage::Blob.all
ActiveStorage::Attachment.all
```

### Option 2 — Rails DB console

Opens a `psql` session connected to the development database:

```bash
bin/rails dbconsole
```

```sql
\dt                       -- list all tables
\d users                  -- describe the users table
SELECT id, email, full_name, city, country FROM users;
SELECT * FROM active_storage_blobs;
```

### Option 3 — Connect directly with psql

```bash
psql -h 127.0.0.1 -U "$PGUSER" -d myapp_development
```

### Option 4 — GUI clients

Connect any PostgreSQL GUI (TablePlus, DBeaver, pgAdmin, Postico) using:

- Host: `127.0.0.1`
- Port: `5432`
- Database: `myapp_development`
- User / password: your `PGUSER` / `PGPASSWORD`

### Main tables

| Table                        | Contents                                   |
| ---------------------------- | ------------------------------------------ |
| `users`                      | Registered users and profile fields        |
| `active_storage_blobs`       | Metadata for uploaded files                |
| `active_storage_attachments` | Links files to records (e.g. user docs)    |

## Running the test suite

```bash
bin/rails test          # unit / integration tests
bin/rails test:system   # system (browser) tests
```

## Useful commands

```bash
bin/rails routes        # list all routes
bin/rails db:migrate    # run pending migrations
bin/rails db:reset      # drop, recreate, and reseed the database
```
