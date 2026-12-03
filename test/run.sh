#!/usr/bin/env bash
# Runs every test/test_*.lua headless with Lua 5.1 from the project root.
# LUA overrides the interpreter; the default is the Lua 5.1 built with the Defold fork.
set -u
cd "$(dirname "$0")/.."
LUA="${LUA:-F:/Creative/Game/Defold/defold-private/tmp/dynamo_home/bin/x86_64-win32/lua.exe}"
status=0
for f in test/test_*.lua; do
	mod="${f%.lua}"
	mod="${mod//\//.}"
	echo "== $f"
	"$LUA" -e "package.path='./?.lua;'..package.path; if not require('$mod') then os.exit(1) end" || status=1
done
exit $status
