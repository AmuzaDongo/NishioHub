# syntax=docker/dockerfile:1

FROM ruby:3.3.6-slim

# Install system dependencies
# Install PostgreSQL 16 client
RUN apt-get update -qq && \
    apt-get install -y --no-install-recommends \
        curl ca-certificates && \
    mkdir -p /usr/share/postgresql-common/pgdg && \
    curl -fsSL \
        https://www.postgresql.org/media/keys/ACCC4CF8.asc \
        -o /usr/share/postgresql-common/pgdg/apt.postgresql.org.asc && \
    . /etc/os-release && \
    echo "deb [signed-by=/usr/share/postgresql-common/pgdg/apt.postgresql.org.asc] https://apt.postgresql.org/pub/repos/apt ${VERSION_CODENAME}-pgdg main" \
        > /etc/apt/sources.list.d/pgdg.list && \
    apt-get update -qq && \
    apt-get install -y --no-install-recommends \
        postgresql-client-16 && \
    rm -rf /var/lib/apt/lists/*

ENV PATH="/usr/lib/postgresql/16/bin:${PATH}"

RUN pg_dump --version && pg_dump --version | grep -E ' 16\.'

WORKDIR /app

# Production environment
ENV RAILS_ENV=production \
    BUNDLE_WITHOUT=development:test \
    BUNDLE_PATH=/usr/local/bundle \
    BUNDLE_JOBS=1 \
    BUNDLE_RETRY=3 \
    BUNDLE_FROZEN=true \
    MAKEFLAGS="-j1" \
    RAILS_LOG_TO_STDOUT=true \
    RAILS_SERVE_STATIC_FILES=true

# Install Ruby dependencies
COPY Gemfile Gemfile.lock ./

# Install the Bundler version specified in Gemfile.lock
RUN BUNDLER_VERSION="$(awk '/^BUNDLED WITH$/{getline; print $1}' Gemfile.lock)" && \
    gem install bundler -v "$BUNDLER_VERSION" --no-document

RUN bundle install --jobs 1 --retry 3

# Copy application files
COPY . .

# Create required directories
RUN mkdir -p tmp/pids tmp/cache log storage && \
    chmod +x bin/docker-entrypoint bin/rails

EXPOSE 3000

ENTRYPOINT ["/app/bin/docker-entrypoint"]

CMD ["./bin/rails", "server", "-b", "0.0.0.0", "-p", "3000"]