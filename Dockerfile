# Serveur multijoueur + version web, dans une seule image.
FROM ghcr.io/cirruslabs/flutter:stable AS build
WORKDIR /src
COPY . .
RUN dart run tool/preparer.dart && flutter build web --release --no-web-resources-cdn
RUN cd packages/quizzy_core && dart pub get && dart compile exe bin/server.dart -o /server

FROM debian:stable-slim
COPY --from=build /server /app/server
COPY --from=build /src/build/web /app/web
USER nobody
ENV PORT=8787
EXPOSE 8787
CMD ["/app/server", "/app/web"]
