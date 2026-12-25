# One GODSEED world. Everything it is built from is in the repository (vendor/): the build needs no network
# beyond the base image.
FROM golang:1.27-alpine AS build
WORKDIR /src
COPY . .
RUN CGO_ENABLED=0 go build -mod=vendor -trimpath -ldflags="-s -w" -o /out/ ./cmd/world ./cmd/bots
RUN mkdir -p /out/journal

FROM scratch
COPY --from=build /out/world /out/bots /
# the journal belongs to the unprivileged user the service runs as
COPY --from=build --chown=65532:65532 /out/journal /journal
USER 65532:65532
ENV GODSEED_LISTEN=:7400 GODSEED_ADMIN=127.0.0.1:7401 GODSEED_JOURNAL=/journal
VOLUME /journal
EXPOSE 7400
STOPSIGNAL SIGTERM
HEALTHCHECK --interval=30s --timeout=6s --start-period=30s CMD ["/world", "-check"]
ENTRYPOINT ["/world"]
