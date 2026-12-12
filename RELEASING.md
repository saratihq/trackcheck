# Releasing Sarati TrackCheck

A release puts one version in three places, and it isn't done until all three have it:

- **npm**: `@sarati/trackcheck`, which `npx` users and the Action's `version` input install.
- **The official MCP Registry**: `io.sarati/trackcheck`, from [`ts/server.json`](https://github.com/saratihq/trackcheck/blob/main/ts/server.json). PulseMCP and GitHub's MCP registry read from it.
- **The Action's major tag**: `v0`, which `uses: saratihq/trackcheck@v0` runs. The Action builds from its own source at that tag, so a release that doesn't move it leaves Action users on the old code.

One command does all three: `sh ts/scripts/release.sh`. Before it existed they were separate manual steps, and AgentReady 0.1.4 reached npm while its registry entry stayed at 0.1.2.

## Each release

1. On a branch, set the new version in `ts/package.json` and `ts/package-lock.json`, then in both `version` fields of `ts/server.json`:

   ```bash
   cd ts && npm version 0.3.2 --no-git-tag-version
   ```

   `ts/test/tracking/docs.test.ts` fails while `server.json` lags behind `package.json`. The `e.g. 0.3.1` examples in `README.md`, `ts/README.md` and `action.yml` are examples of a published version, so they can stay as they are.

2. Open a pull request, wait for CI, and merge it.

3. From a clean checkout of `main` that matches origin:

   ```bash
   git switch main && git pull && sh ts/scripts/release.sh
   ```

The script:

- refuses unless `server.json`'s versions are `package.json`'s, and refuses prereleases;
- **npm**: unless npm already has the version, refuses unless the checkout is clean and `HEAD` is `origin/main`, deletes `ts/dist`, and runs `npm publish` in `ts/` (whose `prepublishOnly` builds and runs the tests);
- **the registry**: unless the registry already has the version, logs in with the `sarati.io` key and runs `mcp-publisher publish`;
- **the tag**: unless origin's `v0` already points at the commit npm published, moves `v0` there and force-pushes it;
- reads all three back and fails unless each has the version.

Each step skips what is already done, so after any failure, fix the cause and run it again.

Check the result:

```bash
npm view @sarati/trackcheck version
curl -s "https://registry.modelcontextprotocol.io/v0.1/servers?search=io.sarati/trackcheck&version=latest"
git ls-remote --tags origin | grep 'refs/tags/v0\^{}'   # the commit v0 points at
```

## One-time setup on a machine

- **npm**: `npm login` as the account that owns the `@sarati` scope.
- **mcp-publisher**: `brew install mcp-publisher`.
- **The registry key**: `~/.mcp-registry-sarati.pem`, the Ed25519 key for the `sarati.io` namespace. AgentReady and Engineer Your Data publish with the same key. Its public half is a TXT record on the apex `sarati.io`. Only for a new key:

  ```bash
  openssl genpkey -algorithm Ed25519 -out ~/.mcp-registry-sarati.pem
  echo "v=MCPv1; k=ed25519; p=$(openssl pkey -in ~/.mcp-registry-sarati.pem -pubout -outform DER | tail -c 32 | base64)"
  # Put that line in a TXT record on sarati.io (not a subdomain) and wait for: dig TXT sarati.io +short
  ```

## Not part of a release

- **The website**: deployed on its own, see [`site/README.md`](https://github.com/saratihq/trackcheck/blob/main/site/README.md).
- **GitHub Releases and the Marketplace**: the script makes neither. Listing the Action on the GitHub Marketplace takes a GitHub Release with "Publish this Action to the GitHub Marketplace" ticked, done by hand.
