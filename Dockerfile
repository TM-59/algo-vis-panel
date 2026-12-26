# Environment for a reproducible build of gtk_window.c.
# This one file gives the same result without installing GTK / PLplot locally:
#   docker build -t algo-vis . && docker run --rm algo-vis
# Dependabot (docker) picks up updates to the base image and the build dependencies.
FROM debian:13-slim

RUN apt-get update && apt-get install -y --no-install-recommends \
        build-essential=12.12 pkg-config=1.8.1-4 libgtk-3-dev=3.24.49-3 \
        libplplot-dev=5.15.0+dfsg2-15+b1 plplot-driver-cairo=5.15.0+dfsg2-15+b1 \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /src
COPY . .
RUN make

CMD ["./gtk_window"]
