## Why

The release workspace needs to check the tools in its pinned image before any build starts.
Packaging the release tools alongside diagnostics lets the workspace adopt one reviewed image for both 3i-d and 3i-e.

## What Changes

- Include Groovy 3.x with XML support, Pandoc, jq, Antora CLI and site generator, Asciidoctor Kroki, serve, dos2unix, curl, unzip, SVN and GPG.
- Exercise licence parsing, documentation conversion and site generation offline before publishing.
- Add `causeway-build v1 doctor` to the existing image with a versioned report and an exit status suitable for automation.
- Reuse the runtime checks in the offline smoke suite on both published architectures.
- Keep the existing build commands, interface version and default user.

## Capabilities

### New Capabilities

- `image-diagnostics` defines the offline command, tool checks, structured results and error behaviour.

### Modified Capabilities

None.

## Impact

CAUSEWAY-4087 step 3i-d affects the packaged launcher, diagnostic implementation, smoke tests and README.
The [workspace change](https://github.com/apache/causeway-workspace/tree/CAUSEWAY-4087-check-release-prerequisites/openspec/changes/check-release-prerequisites) consumes the published image by digest.
Step 3i-e integrates the packaged tools with real projects using this digest.
Credential access, signing and publication remain outside diagnostics.
