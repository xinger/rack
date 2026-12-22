#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p .build
fixture=$(mktemp -d "$PWD/.build/dev test.XXXXXXXX")
trap 'rm -rf -- "$fixture"' EXIT
root="$fixture/main repo"
git init -q -b main "$root"
mkdir -p "$root/web"
printf '%s\n' '{"scripts":{"dev":"node server.js"}}' > "$root/web/package.json"
cat > "$root/web/server.js" <<'JS'
const server = require("net").createServer(c=>c.end("ok"))
server.listen(0, "127.0.0.1", () => {
  console.log("➜  Local:   http://127.0.0.1:" + server.address().port + "/")
  console.log("ready", process.pid, server.address().port)
  require("fs").writeFileSync("running", process.pid + " " + server.address().port)
})
JS
git -C "$root" add web
git -C "$root" -c user.name=Test -c user.email=test@example.invalid commit --no-gpg-sign -qm initial
git -C "$root" worktree add -qb feature/demo "$fixture/other tree"
sparkle=$(./sparkle.sh)
swiftc -F "$sparkle" -Xlinker -rpath -Xlinker "$sparkle" -module-cache-path .build/cache -parse-as-library Sources/*.swift Tests/Check.swift -D CHECK -o .build/check
.build/check "$fixture"
