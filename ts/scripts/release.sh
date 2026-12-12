#!/bin/sh
# The owner's release of @sarati/trackcheck in one command: npm, then the official MCP Registry, then the GitHub
# Action's major tag. Run by the owner, from a clean checkout of main once the version bump is merged (RELEASING.md):
#   sh ts/scripts/release.sh
#
# npm, the registry and the Action's v0 tag were three manual steps, and nothing checked that all three were done:
# AgentReady 0.1.4 reached npm while its registry entry stayed at 0.1.2. Here none of them is a step to remember, and
# the release is not done until all three have the version.
#
# 1. Refuses unless server.json's version and packages[].version are package.json's, and the version is not a
#    prerelease (this would make it npm's latest and move the Action's tag).
# 2. npm: unless npm already has the version, refuses unless the checkout is clean and HEAD is origin/main, then
#    publishes from ts/ with dist/ built afresh (prepublishOnly builds and runs the tests).
# 3. The registry: logs in with the sarati.io key and publishes server.json, unless the registry already has it.
# 4. The Action: points v<major> (v0 for 0.x) at the commit npm published, unless origin's tag already does.
# 5. Reads all three back and fails unless each has the version.
# Each step skips what is already there, so after any failure, run it again.
set -eu
cd "$(dirname "$0")/.."   # ts/, where package.json and server.json are

version=$(node -p 'require("./package.json").version')
case "$version" in
  *-*) echo "$version is a prerelease. Publish it by hand with npm publish --tag next, not with this script." >&2; exit 1 ;;
esac
node -e '
  const s = require("./server.json"), v = process.argv[1];
  const stale = [...new Set([s.version, ...s.packages.map((p) => p.version)])].filter((x) => x !== v);
  if (stale.length) { console.error(`server.json has ${stale.join(", ")}, package.json has ${v}: bump server.json first`); process.exit(1); }
' "$version"
pkg=$(node -p 'require("./package.json").name')        # @sarati/trackcheck
entry=$(node -p 'require("./server.json").name')        # io.sarati/trackcheck
api="https://registry.modelcontextprotocol.io/v0.1/servers/$(printf %s "$entry" | sed 's|/|%2F|')"
tag="v${version%%.*}"                                   # v0 for every 0.x release

on_npm() { [ "$(npm view "$pkg@$version" version 2>/dev/null)" = "$version" ]; }
on_registry() { curl -sf -o /dev/null "$api/versions/$version"; }
# The commit origin's tag points at (the peeled ^{} line of an annotated tag), or nothing.
tagged() {
  git ls-remote --tags origin | awk -v t="refs/tags/$tag" '$2 == t "^{}" { peeled = $1 } $2 == t { ref = $1 } END { print peeled ? peeled : ref }'
}

git fetch --quiet origin main   # so origin/main is current, and the commit to tag is here when npm already has it

if on_npm; then
  echo "npm already has $pkg@$version"
  commit=$(npm view "$pkg@$version" gitHead 2>/dev/null || true)
else
  [ -z "$(git status --porcelain)" ] || { echo "The checkout has uncommitted or untracked files, which npm would publish: commit or remove them first." >&2; exit 1; }
  commit=$(git rev-parse HEAD)
  [ "$commit" = "$(git rev-parse origin/main)" ] || { echo "HEAD is not origin/main: release the merged main, so npm's package and the Action's $tag are a commit on main." >&2; exit 1; }
  rm -rf dist   # tsc never deletes what a removed source file compiled to, and npm would publish it
  npm publish
fi
[ -n "$commit" ] || { echo "npm records no gitHead for $pkg@$version, so the commit for $tag is unknown: move $tag by hand." >&2; exit 1; }

if on_registry; then
  echo "The MCP Registry already has $entry $version"
else
  command -v mcp-publisher > /dev/null || { echo "No mcp-publisher: brew install mcp-publisher" >&2; exit 1; }
  key="$HOME/.mcp-registry-sarati.pem"
  [ -f "$key" ] || { echo "No $key, the sarati.io registry key: see RELEASING.md" >&2; exit 1; }
  # In the environment rather than on the command line, where other processes could read it.
  MCP_PRIVATE_KEY=$(openssl pkey -in "$key" -noout -text | grep -A3 'priv:' | tail -n +2 | tr -d ' :\n') \
    mcp-publisher login dns --domain sarati.io
  mcp-publisher publish
fi

if [ "$(tagged)" = "$commit" ]; then
  echo "origin's $tag already points at $commit"
else
  git tag --force --annotate "$tag" --message "$tag: Sarati TrackCheck GitHub Action (@sarati/trackcheck $version)" "$commit"
  git push --force origin "refs/tags/$tag"
fi

missing=""
on_npm || missing="npm"
on_registry || missing="${missing:+$missing, }the MCP Registry"
[ "$(tagged)" = "$commit" ] || missing="${missing:+$missing, }origin's $tag tag"
if [ -n "$missing" ]; then
  echo "Not released yet: $version is missing from $missing. Run this again in a minute." >&2
  exit 1
fi
echo "Released $version: $pkg on npm, $entry in the MCP Registry, and $tag at $commit for the Action"
