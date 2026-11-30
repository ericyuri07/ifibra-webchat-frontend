# App Flutter (versão web) servido por Caddy, que também repassa /webchat e /opa para o back-end.
# O SDK é baixado direto do Google (as imagens prontas do Flutter não têm a 3.50 ainda).
FROM debian:bookworm-slim AS build
ARG FLUTTER_VERSION=3.50.1
RUN apt-get update \
 && apt-get install -y --no-install-recommends ca-certificates curl git xz-utils unzip \
 && rm -rf /var/lib/apt/lists/* \
 && curl -fsSL "https://storage.googleapis.com/flutter_infra_release/releases/stable/linux/flutter_linux_${FLUTTER_VERSION}-stable.tar.xz" \
    | tar -xJ -C /opt \
 && git config --global --add safe.directory /opt/flutter
ENV PATH="/opt/flutter/bin:${PATH}"
RUN flutter --disable-analytics && flutter precache --web
WORKDIR /src
COPY pubspec.yaml pubspec.lock ./
RUN flutter pub get
COPY . .
ARG API_BASE_URL=/webchat
ARG VAPID_PUBLIC_KEY=
ARG TELEFONE=
ARG WHATSAPP_URL=
ARG SITE_URL=https://ifibratelecom.com.br
ARG PRIVACIDADE_URL=https://ifibratelecom.com.br
RUN flutter build web --release --no-web-resources-cdn \
      --dart-define=API_BASE_URL=$API_BASE_URL \
      --dart-define=VAPID_PUBLIC_KEY=$VAPID_PUBLIC_KEY \
      --dart-define=TELEFONE=$TELEFONE \
      --dart-define=WHATSAPP_URL=$WHATSAPP_URL \
      --dart-define=SITE_URL=$SITE_URL \
      --dart-define=PRIVACIDADE_URL=$PRIVACIDADE_URL \
 && rm -f build/web/flutter_service_worker.js

FROM caddy:2-alpine
COPY Caddyfile /etc/caddy/Caddyfile
COPY --from=build /src/build/web /srv
