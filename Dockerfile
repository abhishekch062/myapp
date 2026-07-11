# syntax=docker/dockerfile:1
# Production image for myapp. Used both by docker-compose (local) and by the
# Kubernetes Deployment (production). Multi-stage: gems + assets are built in a
# "build" stage, then copied into a lean "final" runtime image.

ARG RUBY_VERSION=2.7.8

# ---- Base: OS packages shared by build and runtime ----
FROM ruby:${RUBY_VERSION}-slim AS base

WORKDIR /app

ENV RAILS_ENV=production \
    BUNDLE_DEPLOYMENT=1 \
    BUNDLE_WITHOUT=development:test \
    BUNDLE_PATH=/usr/local/bundle

# libpq5 + postgresql-client are needed at runtime; the rest only to build gems.
RUN apt-get update -qq && \
    apt-get install --no-install-recommends -y \
      libpq5 \
      postgresql-client && \
    rm -rf /var/lib/apt/lists/*

# ---- Build tools shared by the development and build stages ----
FROM base AS build-tools
RUN apt-get update -qq && \
    apt-get install --no-install-recommends -y \
      build-essential \
      libpq-dev \
      git \
      nodejs && \
    rm -rf /var/lib/apt/lists/*

# ---- Development: all gems installed, source mounted at runtime by Compose ----
# Targeted by docker-compose.yml. No assets are precompiled and the source is
# bind-mounted, so code changes are picked up without rebuilding the image.
FROM build-tools AS development
ENV RAILS_ENV=development \
    BUNDLE_DEPLOYMENT=0 \
    BUNDLE_WITHOUT=""
COPY Gemfile Gemfile.lock ./
RUN bundle install
COPY . .
ENTRYPOINT ["/app/bin/docker-entrypoint"]
EXPOSE 3000
CMD ["bundle", "exec", "puma", "-C", "config/puma.rb"]

# ---- Build: compile native gems and precompile assets for production ----
FROM build-tools AS build

# Install gems first so this layer is cached unless the Gemfile changes.
COPY Gemfile Gemfile.lock ./
RUN bundle install && \
    rm -rf "${BUNDLE_PATH}"/ruby/*/cache "${BUNDLE_PATH}"/ruby/*/bundler/gems/*/.git

# Copy the rest of the application.
COPY . .

# Precompile assets. Dummy secrets are enough here — no real credentials are
# read during asset compilation, and nothing secret is baked into the image.
RUN SECRET_KEY_BASE=dummy RAILS_MASTER_KEY=dummy \
      bundle exec rails assets:precompile

# ---- Final: lean runtime image ----
FROM base AS final

# Bring in built gems and the compiled application.
COPY --from=build /usr/local/bundle /usr/local/bundle
COPY --from=build /app /app

# Run as an unprivileged user.
RUN groupadd --system --gid 1000 rails && \
    useradd rails --uid 1000 --gid 1000 --create-home --shell /bin/bash && \
    mkdir -p /app/tmp /app/log /app/storage && \
    chown -R rails:rails /app/db /app/log /app/storage /app/tmp
USER 1000:1000

# Serve compiled assets from the app (no separate web server in the pod).
ENV RAILS_SERVE_STATIC_FILES=true \
    RAILS_LOG_TO_STDOUT=true

ENTRYPOINT ["/app/bin/docker-entrypoint"]
EXPOSE 3000
CMD ["bundle", "exec", "puma", "-C", "config/puma.rb"]
