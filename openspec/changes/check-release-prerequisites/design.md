## Context

The [proposal](proposal.md) exposes the runtime part of `src/main/scripts/smoke.sh` through the installed launcher.
The current `v1` commands expect a target and read source input.
Diagnostics need neither a checkout nor an archive.

## Goals / Non-Goals

Make the pinned image responsible for testing its own toolchain, offline on Linux amd64 and arm64.
Keep source staging, builds, browser installation, credential checks and publication outside the probe.

## Decisions

### Extend the existing launcher

Dispatch exactly `causeway-build v1 doctor` before target parsing or input handling.
Keep `--interface` at 1 because older callers retain identical commands.
A direct command probe detects older images that also report 1.
Use an isolated Python module with fixed argument lists, bounded timeouts and the existing unprivileged user.
A separate image would let the tested environment diverge from the build.

### Package the tools once

Build one multi-platform image with the following additions available to the unprivileged user.

| Consumer | Runtime tools | Representative check |
|---|---|---|
| Licence report and configuration generator | Groovy 3.x with XML support on Java 21, Pandoc | Parse a sample licences XML file and convert HTML to AsciiDoc |
| Jira release notes and baseline calculation | curl, jq | Parse a local JSON fixture |
| Website build and preview | `@antora/cli`, `@antora/site-generator`, `asciidoctor-kroki`, serve, dos2unix | Generate a page using a local Git source and UI bundle, load the extension and check the rendered output |
| Source verification and distribution | unzip, GPG, SVN | Extract a fixture and probe client versions without keys or repositories |

Use the guide’s Groovy 3.x, Pandoc 2.x, Antora 3.1.x, Kroki 0.17.0 and serve 13.x as compatibility baselines.
Resolve compatible versions on both architectures and record any justified deviations before publication.
Use the existing distribution package manager where suitable, verify standalone downloads by checksum and lock the Node dependency tree.
Install the documentation packages together so Antora resolves the generator and extension from an arbitrary checkout without global host packages or runtime downloads.
Keep smoke fixtures local, omit remote diagrams and use temporary state for GPG and SVN.
Leave real signing, credential mounts and publication for 8b and later work.

### Share the runtime policy

Extract version checks from smoke tests into the packaged probe.
Check Java and javac 21, Maven 3.x from 3.9.12 running Java 21, Node 26, npm 11, working Git and Python 3.
Probe each additional tool or installed package version without starting a server, contacting services or opening a user keyring.
Keep packaging assertions, browser library tests and archive exercises in the smoke suite.
Run all independent checks and provide a safe diagnostic code for failures.
Never emit raw stderr, paths, environment values or arbitrary version banners.

### Version the report

Emit one JSON object on stdout with integer `schema` 1, `platform` equal to `linux/amd64` or `linux/arm64`, boolean `ok` and a `tools` object.
Require keys `java`, `javac`, `maven`, `node`, `npm`, `git`, `python`, `groovy`, `pandoc`, `jq`, `antora-cli`, `antora-site-generator`, `asciidoctor-kroki`, `serve`, `dos2unix`, `curl`, `unzip`, `svn` and `gpg`.
Each value contains boolean `ok`, a parsed version string or null, and `error` set to null on success or a stable code such as `missing`, `timeout`, `unreadable` or `unsupported`.
The aggregate and zero exit require all mandatory checks to pass.
A launcher or interpreter failure may prevent a report and must return nonzero.
The caller selects the image digest because the container cannot reliably discover its registry identity.
The workspace validates the envelope and displays fixes without duplicating version policy.

## Risks / Trade-offs

Tool output varies across architectures and updates.
Use fixture banners, negative tests and real smoke runs to catch parser drift.
Reserve incompatible format changes for a new schema.

## Migration Plan

Build and test the complete toolchain on both architectures before a single publication through the existing reviewed tag workflow.
Provide the immutable manifest digest to workspace maintainers and keep the old digest available.
A failed rollout leaves the workspace on its previous lock.
