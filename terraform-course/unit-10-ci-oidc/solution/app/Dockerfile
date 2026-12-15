# Build a static binary, then copy it into an image with no shell and no
# package manager. The final image runs as a non-root user.
FROM golang:1.24-alpine AS build
WORKDIR /src
COPY go.mod ./
COPY *.go ./
RUN CGO_ENABLED=0 go build -trimpath -ldflags="-s -w" -o /slo-service .

FROM gcr.io/distroless/static-debian12:nonroot
COPY --from=build /slo-service /slo-service
EXPOSE 8080
USER nonroot:nonroot
ENTRYPOINT ["/slo-service"]
