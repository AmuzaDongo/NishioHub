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
        postgresql-client \
        && rm -rf /var/lib/apt/lists/*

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