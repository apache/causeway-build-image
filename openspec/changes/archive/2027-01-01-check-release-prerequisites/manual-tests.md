# Manual checks for the release image

Use Bash from the build-image repository root with Linux Docker and access to the package registries for the build.
Use a disposable image tag and no credential mounts.
Repeat on each native platform or select `arch=amd64` and `arch=arm64` with emulation enabled.
Each scenario uses the following setup.

```bash
arch=arm64
image="causeway-build-image:doctor-test-$arch"
docker build --platform "linux/$arch" -t "$image" src/main/docker
run_image() {
    docker run --rm --platform "linux/$arch" --pull=never --network none "$image" "$@"
}
```

## MT-1 [Packaged release tools](specs/image-diagnostics/spec.md#requirement-packaged-release-tools)

**Given** the local image and the XML, HTML, JSON, ZIP and Antora fixtures in `src/main/scripts/smoke.sh`.

**When** running the offline suite and cache check.

```bash
docker run --rm --network none --platform "linux/$arch" -i "$image" bash < src/main/scripts/smoke.sh
docker run --rm --network none --platform "linux/$arch" --user root "$image" test ! -e /root/.m2/repository/org/apache/causeway
```

**Then** both commands exit zero.
Groovy finds the sample artefact, Pandoc emits `*Causeway*`, jq selects CAUSEWAY-4087, unzip reads the layout and Antora renders “Causeway preview fixture” with Kroki loaded.
The suite also checks the existing staging, installation guard and viewer evidence paths.

Result:

## MT-2 [Offline image diagnostics](specs/image-diagnostics/spec.md#requirement-offline-image-diagnostics)

**Given** the default image user, no supplied sources and no network.

**When** running each command separately.

```bash
run_image causeway-build --interface
run_image causeway-build v1 doctor
run_image causeway-build v1 doctor core
run_image causeway-build v2 doctor
```

**Then** the interface remains 1 and doctor exits zero with one schema 1 JSON report for the selected Linux platform.
All 19 entries have a version, true status and null error.
The last two invocations print usage and exit 2.

Result:

## MT-3 [Versioned tool report](specs/image-diagnostics/spec.md#requirement-versioned-tool-report)

**Given** a temporary jq replacement that prints a private marker and fails.

**When** running the following in a disposable container.

```bash
run_image bash -c 'dir=$(mktemp -d)
printf "%s\n" "#!/bin/sh" "echo secret-fixture >&2" "exit 1" > "$dir/jq"
chmod +x "$dir/jq"
PATH="$dir:$PATH" causeway-build v1 doctor'
```

**Then** the command exits 1, jq reports `unreadable`, aggregate success is false, SVN still passes and neither stream includes the marker.
MT-1 also exercises the missing, timeout, unsupported version and malformed banner cases.

Result:

## Cleanup and limits

Containers are removed automatically.
Remove only the disposable image tag with `docker image rm "$image"` after testing each architecture.
Native hosted CI, publication and testing the published digest remain *unverified* until the branch and a reviewed tag are pushed.
Real project licence and website integration belong to step 3i-e.
