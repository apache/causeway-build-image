## 1. Package the release toolchain

- [ ] 1.1 Confirm the dependency audit with workspace maintainers and record compatible versions, sources, integrity checks and licence implications for both architectures.
- [ ] 1.2 Provide Groovy 3.x with XML support, Pandoc, jq, dos2unix, curl, unzip, SVN and GPG in the existing Java 21 runtime.
- [ ] 1.3 Install the locked Antora CLI, generator, Kroki extension and serve dependencies and verify package resolution outside the installation directory.

## 2. Package diagnostics

- [ ] 2.1 Extract the smoke suite’s runtime tool policy including all additional tools into a packaged probe with bounded execution, safe version parsing and platform normalization.
- [ ] 2.2 Return schema 1 JSON with per-tool errors, aggregate status and consistent exit codes.
- [ ] 2.3 Dispatch the exact `causeway-build v1 doctor` command before archive handling and document the contract, compatibility and offline invocation.

## 3. Verify the contract

- [ ] 3.1 Cover valid banners, unsupported versions, missing tools, timeouts, malformed output and sensitive output suppression with fixtures.
- [ ] 3.2 Exercise the installed command in the offline smoke suite, retaining packaging, browser library and existing interface regression checks.
- [ ] 3.3 Build and run the unprivileged image without mounts or networking and check invalid arguments and the absence of source or credential dependencies.
- [ ] 3.4 Add offline fixtures for Groovy XML parsing, Pandoc conversion, jq selection, ZIP extraction and a minimal Antora build with Kroki loaded and rendered output assertions.
- [ ] 3.5 Verify the same report contract on Linux amd64 and arm64 and document how workspace maintainers can verify a released digest.
