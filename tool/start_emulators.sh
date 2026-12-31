#!/bin/bash
# Firebase エミュレーターを起動する。終了時にデータを .emulator-data/ へ保存する。
# --lan: 同じネットワークの実機からも接続できるようにする
set -euo pipefail
cd "$(dirname "$0")/.."

PROJECT_ID="kasampo-67a68"
DATA_DIR=".emulator-data"
STUDIO_JAVA="/Applications/Android Studio.app/Contents/jbr/Contents/Home"

if ! java -version >/dev/null 2>&1 && [ -x "$STUDIO_JAVA/bin/java" ]; then
  export JAVA_HOME="$STUDIO_JAVA"
  export PATH="$JAVA_HOME/bin:$PATH"
fi
if ! java -version >/dev/null 2>&1; then
  echo "Java 21 以上が見つかりません。インストールしてください。" >&2
  exit 1
fi

args=(--project "$PROJECT_ID" --export-on-exit "$DATA_DIR")
[ -d "$DATA_DIR" ] && args+=(--import "$DATA_DIR")

if [ "${1:-}" = "--lan" ]; then
  config="firebase.lan.json"
  trap 'rm -f "$config"' EXIT
  node -e '
    const fs = require("fs");
    const c = JSON.parse(fs.readFileSync("firebase.json", "utf8"));
    for (const k of ["auth", "firestore", "storage"]) c.emulators[k].host = "0.0.0.0";
    fs.writeFileSync(process.argv[1], JSON.stringify(c));
  ' "$config"
  args+=(--config "$config")
fi

firebase emulators:start --only auth,firestore,storage "${args[@]}"
