FROM --platform=$BUILDPLATFORM mcr.microsoft.com/dotnet/sdk:11.0@sha256:6a14ece77c00a311b43289dd63ba7ae5aec70242374648fb9c32e629a1434f7d AS publish
WORKDIR /src
COPY global.json ./
RUN apt-get update && apt-get install -y --no-install-recommends python3 \
    && dotnet workload install wasm-tools
COPY Directory.*.props Directory.Build.targets ./
COPY Pkmds.Core/ Pkmds.Core/
COPY Pkmds.Rcl/ Pkmds.Rcl/
COPY Pkmds.Web/ Pkmds.Web/
RUN dotnet publish Pkmds.Web/Pkmds.Web.csproj -c Release -o /publish

FROM --platform=$BUILDPLATFORM docker.io/library/node:24-alpine@sha256:0b019592717d952c939500c73f855a8441f7b6d0b9ad4b4cdcaf086c7de477c4 AS assets
WORKDIR /app
COPY tools/stamp-service-worker.mjs tools/verify-service-worker-assets.mjs ./
COPY --from=publish /publish/wwwroot ./wwwroot
RUN node stamp-service-worker.mjs wwwroot "$(sha256sum wwwroot/service-worker-assets.js | cut -d' ' -f1)" \
    && node verify-service-worker-assets.mjs wwwroot

FROM docker.io/library/caddy:2-alpine@sha256:003a97808e781aa9f7e75cc2f43d34d461099031faf5e20faefb9f61126836f0
ARG REVISION=unknown
ARG VERSION=local
LABEL org.opencontainers.image.source="https://github.com/tjmaynes/PKMDS-Blazor" \
      org.opencontainers.image.revision=$REVISION \
      org.opencontainers.image.version=$VERSION
COPY Caddyfile /etc/caddy/Caddyfile
COPY --from=assets /app/wwwroot/ /srv/
USER 65534:65534
EXPOSE 8080
