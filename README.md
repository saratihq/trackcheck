# Sarati TrackCheck

[![npm](https://img.shields.io/npm/v/@sarati/trackcheck)](https://www.npmjs.com/package/@sarati/trackcheck)

[`@sarati/trackcheck`](https://www.npmjs.com/package/@sarati/trackcheck) checks product analytics tracking: a **tracking audit** compares the tracking calls in your code with your tracking plan and the events your analytics tools actually received, from the command line, in CI or from your AI assistant. Its **MCP server** also gives AI assistants (Claude, Cursor, VS Code and others) a sandboxed local DuckDB engine for profiling, quality checks, SQL and charts over your data files. Website: [trackcheck.sarati.io](https://trackcheck.sarati.io).

Both run on your machine. The audit parses your code as text and never executes or installs anything from it; the MCP server can only read and write inside the folder you give it. Requires Node.js 22.12 or later.

## Tracking audit

Tracking drifts: an event is renamed in code but not in the plan, a property changes type, someone ships a call nobody planned, and a dashboard quietly breaks. The audit reads three inputs and reports where they disagree:

- **Code**: tracking calls in JavaScript, TypeScript, JSX/TSX, Vue and Svelte. Direct calls to PostHog, Segment, RudderStack, Mixpanel, Amplitude, GA4, Heap, Google Tag Manager, Firebase, Snowplow, Braze and Vercel Analytics are found automatically, along with your own wrappers around them, requests that post events to your own analytics endpoint, and event names kept in constants.
- **Plan** (optional): a YAML tracking plan in your repo, or an export from Avo, Segment Protocols, Amplitude or Mixpanel Lexicon (beta).
- **Data** (optional): raw event exports, read locally with DuckDB (the vendor export layouts are beta).

Code alone already finds naming outliers, near-duplicate event names and names that can't be resolved, and, once you switch that rule on, call sites of one event sending different properties. A plan adds unplanned events, planned events no code sends, and missing or mistyped properties. Exported data adds planned events that never arrived, events that arrive but no code sends, and properties arriving with mixed types.

### Quick start

```bash
cd your-repo
npx @sarati/trackcheck audit init  # writes a commented tracking.config.yaml
npx @sarati/trackcheck audit       # Markdown report on stdout
```

The report also says what the audit could read in each repo (files scanned, files in languages it doesn't read, analytics imports with no recognised call, functions that look like unrecognised wrappers), so a thin result is never silent. Findings can be turned off or re-ranked per rule, ignored in the config or with a `// tracking-audit-ignore` comment, and compared against a baseline so CI fails only on new ones.

```bash
npx @sarati/trackcheck audit --format sarif --out audit.sarif            # markdown (default), json or sarif
npx @sarati/trackcheck audit --format json --out baseline.json           # the JSON report is also the baseline format
npx @sarati/trackcheck audit --baseline baseline.json --fail-on warning  # only findings not in the baseline count
npx @sarati/trackcheck audit calls --format csv --out calls.csv          # every call site found, for review
```

Exit codes: `0` passed, `1` findings at or above `--fail-on`, `2` usage or config error.

Accuracy is measured against call sites labelled by hand in open-source repos. On the blind set, labelled before the audit ever ran on it, a first run with no configuration finds 63.0% of the labelled tracking calls, and every call it reports in the labelled files is real; declaring the wrappers its report suggests raises that to 90.4%. See [Accuracy](https://github.com/saratihq/trackcheck/blob/main/ts/README.md#accuracy) for every set and what the numbers leave out.

## GitHub Action

Runs the audit on pull requests and pushes: findings appear as code scanning annotations, the report goes to the job summary, and a pull request comment lists the findings the pull request adds (updated on each push, and reduced to a short note once none are left). On pull requests it reports only the findings the pull request adds. A comment that can't be posted, for example with Dependabot's read-only token, never fails the run.

```yaml
name: Tracking audit
on:
  pull_request:
  push:
    branches: [main]

permissions:
  contents: read
  security-events: write   # code scanning annotations
  pull-requests: write     # the pull request comment

jobs:
  audit:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v7
      - uses: saratihq/trackcheck@v0
        with:
          config: tracking.config.yaml   # default
          fail-on: error                 # error | warning | never
          baseline: auto                 # auto | none | path to a JSON report
          comment: true
          upload-sarif: auto             # auto | true | false
          # version: 0.3.1               # run this npm release instead of the action's own source
```

`baseline: auto` audits the pull request's base commit too and reports and fails only on findings that are new; on pushes every finding is reported. `upload-sarif: auto` uploads to code scanning when the repository has it and otherwise skips the upload with a notice instead of failing.

`@v0` moves to each new 0.x release of the action. For runs that never change, pin a commit SHA instead: `uses: saratihq/trackcheck@<commit-sha>`.

## MCP server

**Claude Code**

```bash
claude mcp add sarati-trackcheck -- npx -y @sarati/trackcheck --workspace /path/to/data
```

**Claude Desktop** (`claude_desktop_config.json`; the same block works for Cursor and other MCP clients)

```json
{
  "mcpServers": {
    "sarati-trackcheck": {
      "command": "npx",
      "args": ["-y", "@sarati/trackcheck", "--workspace", "/path/to/data"]
    }
  }
}
```

The workspace is the only folder the server can touch. Besides the data tools (`describe_data`, `query`, `profile_data`, `data_quality_report`, `validate_schema`, `create_chart` and more), it exposes the audit as `audit_tracking` and `find_tracking_calls`, so you can ask "where do we track `Checkout Completed`?" or "audit our tracking against the plan". `find_tracking_calls` returns its results in pages, with a compact mode that lists every call of a large repo in a few pages. For those, point the workspace at a folder that contains your repos and the audit config.

## Documentation

- [Package README](https://github.com/saratihq/trackcheck/blob/main/ts/README.md): every tool, CLI option and config key, the Action's inputs, and measured accuracy.
- [Tracking audit design](https://github.com/saratihq/trackcheck/blob/main/ts/docs/tracking-audit.md): how calls are found and compared.
- [Tracking plans](https://github.com/saratihq/trackcheck/blob/main/ts/docs/tracking-plan.md): the YAML plan format and the vendor exports it reads.

## The Python package (0.1.x)

TrackCheck grew out of a Python MCP server, [`engineer-your-data` on PyPI](https://pypi.org/project/engineer-your-data/), which now lives in its own repository, [saratihq/engineer-your-data-mcp](https://github.com/saratihq/engineer-your-data-mcp). TrackCheck's data tools pass file references instead of whole datasets, so large files no longer fill the conversation; the [migration table](https://github.com/saratihq/trackcheck/blob/main/ts/README.md#migrating-from-the-python-package-01x) maps the old tools to the new ones.

## License

MIT. See [LICENSE](https://github.com/saratihq/trackcheck/blob/main/LICENSE).
