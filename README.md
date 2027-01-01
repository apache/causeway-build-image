# Apache Causeway build image

Causeway maintainers own this Linux toolchain independently of the framework release.
The image supplies versioned build commands.
The framework repository owns the reactor and viewer test expectations.
The [release workspace](https://github.com/apache/causeway-workspace) owns the verification launcher and image digest.
The image contains no Causeway sources, repository cache or release credentials.

## IntelliJ IDEA

Open the root [pom.xml](pom.xml) as a Maven project.
The POM registers the Docker context and shell scripts as resources.
Maven import requires no framework checkout and does not run Docker.

## Local checks

Run from the image checkout with Docker and network access for the base pulls.

```bash
docker build -t causeway-build-image:local src/main/docker
docker run --rm --network none -i causeway-build-image:local bash < src/main/scripts/smoke.sh
docker run --rm --network none --user root causeway-build-image:local test ! -e /root/.m2/repository/org/apache/causeway
```

The target platforms are Linux arm64 and amd64.
Require both native CI smoke tests before publication.
The image runs Maven 3.9.12 or newer in the 3.x series on Temurin 21, with Node 26, npm 11 and Python 3.
Only the Maven distribution comes from the Maven image, so a different JDK in its tag cannot change the runtime JDK.
The Temurin base supplies Java and javac.
The image installs Bash, CA certificates, Git, Python, Node's runtime libraries and the system libraries and fonts needed by headless Chromium.
The Dockerfile selects multi-platform manifests by digest.
Dependabot checks the Dockerfile and Actions weekly.
Dependabot branches run verification on pull requests only, while other branches and tags retain push verification.
The offline smoke test checks the toolchain and loads Chromium's shared libraries as a non-root user.

## Release tools

The same Linux image supplies these tools on amd64 and arm64.
The default user can run them outside the installation directory without host packages.

| Use | Tools and sources |
|---|---|
| Licence reports and configuration pages | Groovy 3.0.25 with XML support from Maven Central, checked against the Dockerfile SHA-512 |
| HTML conversion | Ubuntu Noble Pandoc 3.1.3 supports the guide’s `--wrap=none -f html -t asciidoc` invocation and avoids a separate legacy 2.x installation |
| Jira and archive checks | Ubuntu curl 8.x, jq 1.7, dos2unix 7.x and unzip 6.x |
| Site generation and preview | Antora CLI and generator 3.1.15, asciidoctor-kroki 0.17.0 and serve 13.0.4 from the [npm lockfile](src/main/docker/docs/package-lock.json) |
| Distribution clients | Ubuntu Subversion 1.14 and GPG 2.4, without credentials |

Ubuntu package versions follow the signed Noble repositories at build time.
The npm stage checks integrity using `npm ci` with lifecycle scripts disabled.
Only the Antora wrapper sets the documentation module path to avoid changing viewer dependency resolution.
The offline tests parse sample licence XML, convert HTML, select a Jira key, extract a ZIP entry and render a local Antora page with Kroki loaded.
Actual project reports and site previews are workspace integration checks.

## Image diagnostics

Run the installed command without source input, network access or credentials.
For a released image, replace `causeway-build-image:local` with the full reviewed `repository@sha256:…` from the publication workflow.
Pull that reference first for the selected platform and run the same check on both architectures before adopting the digest.

```bash
docker run --rm --pull=never --network none causeway-build-image:local causeway-build v1 doctor
```

The command writes one JSON object with `schema` 1, `platform`, `ok` and a `tools` map.
Each tool reports `ok`, a numeric version string when available and an error code or null.
The codes are `missing`, `unsupported`, `timeout` and `unreadable`.
Any unsupported platform, failed tool or invalid invocation gives a nonzero exit.
Treat a missing report as failure even on older images that advertise interface 1.
The quick check reads the installed serve and Kroki metadata offline.
Use the smoke suite for functional coverage.
A pass establishes tool availability only and grants no signing or publication access.

## Browser acceptance tests

The image contains no Playwright distribution or browser binaries.
The viewer's Maven profiles select the Playwright Java client and its driver.
The sample scripts use that same dependency to download matching Chromium into the test user's cache.
Allow network access for the browser download and reuse the same container for both suites.
The variable below suppresses automatic downloads of other browsers when the Java client starts.
The explicit Chromium installation still runs.
Ordinary verification requires no browser download.

After installing the framework into the container's Maven repository, run these commands from the pinned viewer root.

```bash
export PLAYWRIGHT_SKIP_BROWSER_DOWNLOAD=1
./sample-htmx-petclinic/test.sh --install-browser -B -ntp
./sample-vue-petclinic/test.sh --install-browser -B -ntp
```

Run these acceptance tests when changing the base distribution or browser libraries.
The scripts exercise the installed browser without a separate Playwright CLI on the host.

## Command interface v1

Run `causeway-build --help` in the image for usage.
The offline probe `causeway-build --interface` prints `1`.
Shell invocations such as `docker run --rm causeway-build-image:local bash` remain available.

Supply separate arguments to `causeway-build v1 {stage|install|verify} {core|viewer}`.
The viewer scope builds core with the additional viewer profile.
Only use reviewed images for staging because they can read the checkout.

* `stage` runs offline with the checkout mounted read-only at `/source`.
  Send the output of `git ls-files --stage -z` followed by one extra NUL for core and then, if selected, for the viewer.
  Save the tar output only on success.
* `install` consumes the completed staging archive on standard input and uses a writable cache at `/repository` with the caller's non-root UID and GID.
  It runs Maven install with Java tests skipped.
* `verify` consumes committed Git tar archives, with viewer entries prefixed by `viewers/webcomponents/`, and runs clean verification with a fresh repository.
  Combined verification reads `scripts/ci/viewer-tests.list` from core.
  Supply one unique `node execution-id` or `java module-name` per line and include both kinds.
  Names start with an ASCII letter or digit and may also contain underscores and hyphens.

## Local integration

Run the [local checks](#local-checks) above for an unpublished image.
To test a published digest against committed sources, initialise a clean release workspace with the reviewed digest committed in its root `build-image.lock`.
Run these commands from the workspace root.

```bash
./build.sh init --no-publishing
./build.sh verify
./build.sh verify --viewer
```

The workspace uses the image's verify command.
For local development and snapshot installation, follow the [native Maven instructions](https://github.com/apache/causeway/blob/main/README.adoc#build-the-framework-locally).

## Personal Docker Hub trials

Create a public repository in your Docker Hub account and log in locally with `docker login`.
Use a Docker builder that supports both Linux amd64 and arm64, with emulation for the other architecture if necessary.
Replace `myaccount` below with your Docker Hub username.

```bash
./src/main/scripts/publish-local.sh myaccount/apache-causeway-build-image 1.0.0-trial.1
./src/main/scripts/publish-local.sh --push myaccount/apache-causeway-build-image 1.0.0-trial.1
```

The first command builds and smoke-tests both images locally.
The second repeats the checks, pushes platform tags and creates the combined trial tag.
It checks anonymous access to the resulting manifest and prints its immutable reference.
Choose a new trial number for each publication.
The script rejects the Apache namespace and accepts only trial versions.
Keep personal credentials on your workstation and leave the shared publisher and framework pin unchanged.

## Publishing

Keep the GitHub Actions variable `BUILD_IMAGE` set to `docker.io/apache/causeway-build-image`.
For temporary publishing, set the optional Actions secret `BUILD_IMAGE_OVERRIDE` to `docker.io/ACCOUNT/REPOSITORY` without a tag or digest.
Both platform jobs and the combined image use the override when it is nonempty.
Use credentials with push access to the selected Docker Hub repository.
To resume official publishing, remove the override and switch the credentials back to the Apache account before the next publication.
The image repository must allow anonymous pulls even when its name is stored as a secret.

Configure the `build-image-publication` environment with required reviewers, deployment rules allowing the `main` branch and `v*` tags and scoped `REGISTRY_USERNAME` and `REGISTRY_TOKEN` secrets.
Enable immutable version tags at the registry before the first publication.
PR checks need only read access to sources.

### Tag a release

After review, run [tag-release.sh](tag-release.sh) from the repository root on a clean `main` checkout with Git and an authenticated GitHub CLI.
Run `./tag-release.sh -h` for help.
Use a fresh numeric version without the `v` prefix.
The first command previews the tag and the second creates and pushes it, triggering publication.

```bash
./tag-release.sh -v 1.2.0
./tag-release.sh -v 1.2.0 -p
```

The helper checks that local `main` matches the live `origin/main` and that **Verify build image** passed for that commit.
It refuses existing local or remote tags and pushes only the new annotated tag.
If a push fails, check `git ls-remote --tags origin refs/tags/v1.2.0` before retrying the push with `git push --no-follow-tags origin refs/tags/v1.2.0`.
If the tag is already on GitHub, inspect the publication workflow before taking further action.

The workflow strips the leading `v` and checks that the commit belongs to `main` before uploading either platform.
Ordinary branch pushes, tag updates and deletions do not publish images.
As a manual alternative, dispatch **Publish reviewed build image** on `main` with an unused numeric `major.minor.patch` version without the `v` prefix.

Increment the major version for incompatible runtime changes, minor for additional capabilities and patch for compatible updates.
The workflow smoke-tests native images before pushing revision-specific tags, creates the combined version and checks anonymous access.
Record the source SHA, version, platform tool versions and index digest from the run.
Use the full repository plus `@sha256:…` in a separate workspace pin change and repeat verification in both scopes from clean inputs.
Confirm anonymous pulls for both architectures and the required interface before adoption.
Keep older images available so earlier workspace commits remain reproducible.

## Licensing

The Dockerfile, scripts and workflows are provided under the [Apache License 2.0](LICENSE).
See [NOTICE](NOTICE) for attribution.
The Maven, Eclipse Temurin and Node.js images and their bundled tools retain their respective licences.
Keep Groovy’s Apache licence and NOTICE, Ubuntu package copyright files and the npm packages’ licence files with their distributions.
The toolchain includes third-party copyleft software such as Pandoc and GPG and dependencies under MPL and LGPL terms.
Review attribution and corresponding source distribution obligations for both platforms before publishing.
Inspect the pinned distributions and preserve required notices before publishing an image.
