#!/bin/sh
set -e
mkdir -p .tmp
if [ ! -f /jdk/lib/modules ] && [ ! -f jdk/lib/modules ]; then
  echo "Bootstrapping Java 21 runtime (first run auto-fetches Temurin 21 into /jdk) ..."
  java -Xverify:none -cp tla/tla2tools.jar tlc2.TLC -h >/dev/null || true
fi
echo "Starting Orbit Quint + TLC Workbench on port ${PORT:-4040} ..."
exec node quint-workbench/server.mjs
