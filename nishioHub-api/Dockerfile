# syntax=docker/dockerfile:1

FROM ruby:3.3.6-slim

# Install system dependencies
RUN apt-get update -qq && \
    apt-get install -y --no-install-recommends \
        build-essential \
        git \
        curl \
        ca-certificates \
        libpq-dev \
        libyaml-dev \
        libssl-dev \
        libffi-dev \
        libxml2-dev \
        libxslt1-dev \
        zlib1g-dev \
        pkg-config \
        imagemagick \
        libvips \
    && rm -rf /var/lib/apt/lists/*

# Configure official PostgreSQL APT repository
RUN install -d /usr/share/postgresql-common/pgdg && \
    curl -fsSL \
        https://www.postgresql.org/media/keys/ACCC4CF8.asc \
        -o /usr/share/postgresql-common/pgdg/apt.postgresql.org.asc && \
    . /etc/os-release && \
    echo "deb [signed-by=/usr/share/postgresql-common/pgdg/apt.postgresql.org.asc] https://apt.postgresql.org/pub/repos/apt ${VERSION_CODENAME}-pgdg main" \
        > /etc/apt/sources.list.d/pgdg.list && \
    apt-get update -qq && \
    apt-get install -y --no-install-recommends \
        postgresql-client-16 \
    && rm -rf /var/lib/apt/lists/*

# Ensure PostgreSQL 16 binaries take priority
ENV PATH="/usr/lib/postgresql/16/bin:${PATH}"

# Verify PostgreSQL client installation during image build
RUN pg_dump --version && \
    psql --version && \
    pg_dump --version | grep -E ' 16\.'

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

# Copy Ruby dependency files
COPY Gemfile Gemfile.lock ./

# Install the Bundler version specified in Gemfile.lock
RUN BUNDLER_VERSION="$(awk '/^BUNDLED WITH$/{getline; print $1}' Gemfile.lock)" && \
    gem install bundler -v "$BUNDLER_VERSION" --no-document

# Install Ruby dependencies
RUN bundle install --jobs 1 --retry 3

# Copy application files
COPY . .

# Create required application directories
RUN mkdir -p \
        tmp/pids \
        tmp/cache \
        log \
        storage && \
    chmod +x bin/docker-entrypoint bin/rails

# Expose Rails application port
EXPOSE 3000

# Set application entrypoint
ENTRYPOINT ["/app/bin/docker-entrypoint"]

# Start Rails production server
CMD ["./bin/rails", "server", "-b", "0.0.0.0", "-p", "3000"]