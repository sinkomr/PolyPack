# PolyPack as one container with the Rust server (native/server), which also serves the built
# website. This is the image that is deployed (fly.toml builds ./Dockerfile). Dockerfile.node builds
# the Node server it replaced, which reads the same database: docs/DEPLOY_FLY.md, "The Rust
# server", says how to return to it. deploy/fly/image-smoke.sh builds and tries this image.
#
# Three stages: the server is compiled, the website is built, and the last stage holds only the
# binary, the website and the record files the server reads. No Node runs in the deployed image: the
# operator's tools (db-space, pieces-unpack, configs-unpack, backup-dump) are subcommands of the
# binary, `/app/polypack-server <subcommand>`; see docs/DEPLOY_FLY.md.

FROM rust:1-slim-bookworm AS server
WORKDIR /src/native
COPY native/Cargo.toml native/Cargo.lock ./
COPY native/js js
COPY native/flat flat
COPY native/client client
COPY native/curved curved
COPY native/surface surface
COPY native/sphere sphere
COPY native/torus torus
COPY native/boundary boundary
COPY native/polyhedra polyhedra
COPY native/balls balls
COPY native/ndim ndim
COPY native/spaces spaces
COPY native/spaceauto spaceauto
COPY native/methods methods
COPY native/server server
# --locked: the versions of Cargo.lock, nothing newer
RUN cargo build --release --locked -p polypack-server

FROM node:24-slim AS web
WORKDIR /app
COPY package.json package-lock.json ./
COPY apps/server/package.json apps/server/
COPY apps/web/package.json apps/web/
COPY apps/volunteer/package.json apps/volunteer/
COPY packages/geometry/package.json packages/geometry/
COPY packages/solver/package.json packages/solver/
COPY packages/surface/package.json packages/surface/
COPY packages/curved/package.json packages/curved/
COPY packages/sphere/package.json packages/sphere/
COPY packages/torus/package.json packages/torus/
COPY packages/spaces/package.json packages/spaces/
COPY packages/polyhedra/package.json packages/polyhedra/
COPY packages/boundary/package.json packages/boundary/
COPY packages/balls/package.json packages/balls/
COPY packages/view3d/package.json packages/view3d/
COPY packages/methods/package.json packages/methods/
COPY packages/ndim/package.json packages/ndim/
COPY packages/ndspace/package.json packages/ndspace/
RUN npm ci --no-audit --no-fund
COPY tsconfig.base.json ./
COPY packages packages
COPY apps apps
COPY data/records.json data/records.json
COPY data/surface/records.json data/surface/records.json
COPY data/curved/records.json data/curved/records.json
COPY data/sphere/records.json data/sphere/records.json
COPY data/torus/records.json data/torus/records.json
COPY data/boundary/records.json data/boundary/records.json
COPY data/polyhedra/records.json data/polyhedra/records.json
COPY data/polyhedra/configs data/polyhedra/configs
COPY data/ndim/records.json data/ndim/records.json
COPY data/ndim/configs data/ndim/configs
RUN npm run build

# Plain Debian: the binary holds SQLite and zlib itself and the server makes no outbound connection,
# so the image needs no packages, not even certificates. The same Debian release as the build stage
# (rust:1-slim-bookworm), so the same C library.
FROM debian:bookworm-slim
# The server finds its files below its working directory, laid out as in the repository:
# data/records.json, data/<space>/records.json, the configurations read on demand
# (data/polyhedra/configs, data/ndim/configs) and the built website in apps/web/dist.
WORKDIR /app
COPY --from=server /src/native/target/release/polypack-server /app/polypack-server
COPY --from=web /app/apps/web/dist apps/web/dist
COPY data/records.json data/records.json
COPY data/surface/records.json data/surface/records.json
COPY data/curved/records.json data/curved/records.json
COPY data/sphere/records.json data/sphere/records.json
COPY data/torus/records.json data/torus/records.json
COPY data/boundary/records.json data/boundary/records.json
COPY data/polyhedra/records.json data/polyhedra/records.json
COPY data/polyhedra/configs data/polyhedra/configs
COPY data/ndim/records.json data/ndim/records.json
COPY data/ndim/configs data/ndim/configs

ENV PORT=8080 HOST=0.0.0.0 DATABASE_PATH=/data/polypack.sqlite
EXPOSE 8080
# The server is process 1 and handles SIGTERM itself, so a deploy stops it cleanly.
CMD ["/app/polypack-server"]
