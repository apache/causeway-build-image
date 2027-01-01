# Image diagnostics

## Purpose

Define the release tools packaged in the Causeway build image and the offline checks that report their availability to the release workspace.

## Requirements

### Requirement: Packaged release tools

The same image SHALL provide Groovy 3.x with XML support, Pandoc, jq, Antora CLI and site generator, Asciidoctor Kroki, serve, dos2unix, curl, unzip, SVN and GPG to the default user on Linux amd64 and arm64.

#### Scenario: Exercise the toolchain before publication

- **WHEN** the installed image runs its offline smoke suite without host tools or credentials
- **THEN** Groovy parses licence XML, Pandoc converts HTML to AsciiDoc and Antora loads Kroki and generates a verifiable page from local inputs
- **AND** a missing tool, broken package resolution or incorrect fixture output fails verification without signing, publishing or fetching runtime packages

### Requirement: Offline image diagnostics

The image SHALL support `causeway-build v1 doctor` as its default unprivileged user without source input, network access, host mounts or credentials.

#### Scenario: Inspect the packaged runtime

- **WHEN** the command runs on a supported Linux amd64 or arm64 build image
- **THEN** it checks Java, javac, Maven and its JVM, Node, npm, Git, Python and every packaged release tool using the runtime policy shared with the smoke suite
- **AND** it exits zero only when all required tools and the platform pass
- **AND** it neither reads a source archive nor starts a build, installs packages or downloads browsers

#### Scenario: Preserve the existing launcher

- **WHEN** an existing caller queries the interface or invokes stage, verify or install
- **THEN** interface 1 and existing input and output contracts remain unchanged
- **AND** diagnostics with extra arguments or an unknown interface fail without starting another operation

### Requirement: Versioned tool report

The diagnostic command SHALL emit one schema 1 JSON object with normalized platform, aggregate success and per-tool results when the diagnostic runtime starts.

#### Scenario: Successful tool report

- **WHEN** the probe succeeds
- **THEN** stdout contains only the JSON report with true aggregate status and a successful result, parsed version and null error for each required tool

#### Scenario: Incompatible or unavailable tool

- **WHEN** a required tool is missing, times out, reports an unsupported version or produces unreadable output
- **THEN** the probe exits nonzero, marks the aggregate and affected tool failed and reports a stable error code while checking independent tools
- **AND** the output excludes raw command logs, environment values and credentials
