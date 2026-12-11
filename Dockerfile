FROM debian:bookworm-slim

RUN apt-get update \
    && apt-get install -y --no-install-recommends fortune-mod fortunes-min cowsay netcat-openbsd tini \
    && rm -rf /var/lib/apt/lists/* \
    && useradd --uid 10001 --create-home wisecow

# Debian installs fortune and cowsay in /usr/games
ENV PATH="/usr/games:${PATH}"

# The script creates a named pipe in its working directory, so it must be writable
WORKDIR /home/wisecow
COPY --chmod=0755 wisecow.sh /usr/local/bin/wisecow.sh

USER 10001
EXPOSE 4499

# tini forwards SIGTERM so the container stops promptly
ENTRYPOINT ["/usr/bin/tini", "-g", "--"]
CMD ["/usr/local/bin/wisecow.sh"]
