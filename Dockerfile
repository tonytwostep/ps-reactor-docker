
# syntax=docker/dockerfile:1

FROM debian:12-slim

ARG REACTOR_VERSION=unknown

LABEL org.opencontainers.image.title="Reactor"
LABEL org.opencontainers.image.description="Containerized PSReactor"
LABEL org.opencontainers.image.source="https://gitlab.com/psreactor/core"
LABEL org.opencontainers.image.version="${REACTOR_VERSION}"

ENV DEBIAN_FRONTEND=noninteractive
ENV HOME=/home/reactor
ENV XDG_CONFIG_HOME=/home/reactor/.config

RUN apt-get update && apt-get install -y --no-install-recommends \
  ca-certificates \
  iputils-ping \
  libgcc-s1 \
  libstdc++6 \
  libssl3 \
  tar \
  && rm -rf /var/lib/apt/lists/*


# Create an unprivileged application user.
ARG REACTOR_UID=1000
ARG REACTOR_GID=1000

RUN groupadd --gid ${REACTOR_GID} reactor \
  && useradd \
  --uid ${REACTOR_UID} \
  --gid ${REACTOR_GID} \
  --create-home \
  --home-dir /home/reactor \
  --shell /usr/sbin/nologin \
  reactor

# Extract the upstream release.
COPY reactor.tar.gz /tmp/reactor.tar.gz

RUN mkdir -p /opt/reactor \
  && tar -xzf /tmp/reactor.tar.gz -C /opt/reactor \
  && rm /tmp/reactor.tar.gz \
  && REACTOR_BIN="$(find /opt/reactor -type f -name reactor -perm /111 -print -quit)" \
  && test -n "$REACTOR_BIN" \
  && ln -s "$REACTOR_BIN" /usr/local/bin/reactor \
  && mkdir -p /home/reactor/.config/reactor \
  && chown -R reactor:reactor /home/reactor

# Container entrypoint.
COPY reactor-entrypoint.sh /usr/local/bin/reactor-entrypoint

RUN chmod 755 /usr/local/bin/reactor-entrypoint

USER reactor

WORKDIR /home/reactor

ENTRYPOINT ["/usr/local/bin/reactor-entrypoint"]

CMD ["run"]

