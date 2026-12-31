# Apache Causeway build-image agent guidance

Work from the repository root.
Write Markdown prose with one sentence per source line.
Follow the [branch and commit conventions](.agents/standards/commit-messages.md).

## Verification

Run applicable checks and report failures, skips and unverified behaviour.
Check `git diff --check` and `git diff --cached --check`.
For documentation and agent instructions, check formatting, links, examples and local skill references.
Documentation-only changes need no image build.

For image changes follow the [local checks](README.md#local-checks) and [verification workflow](.github/workflows/verify.yml).
The root POM supports IDE import.
With Docker running, build the image and check it offline.

```sh
docker build -t causeway-build-image:check src/main/docker
docker run --rm --network none -i causeway-build-image:check bash < src/main/scripts/smoke.sh
docker run --rm --network none --user root causeway-build-image:check test ! -e /root/.m2/repository/org/apache/causeway
```

Report the architecture tested and check CI for both AMD64 and ARM64.
For shell changes run `bash -n` on each affected Bash script.
Keep verification separate from tagging and publishing.
Do not mount credentials for smoke tests.

## OpenSpec

OpenSpec is optional.
Use the OpenSpec CLI and the [local workflow](.agents/standards/openspec-workflow.md).
Start with `$openspec` for routing or `$openspec-oneshot` for a complete change.
Keep one active change per worktree.
By default have a second agent run `openspec-review` after implementation and before archive.
Commit its report separately and only push on request.
Run `openspec validate "<name>" --type change --strict` before archive and validate affected specs after sync.
Keep the synced specs and archived change together.

## Updating shared skills

Use the [lock](.agents/upstream.lock) to identify the reviewed [shared source](https://github.com/apache/causeway-agent-skills).
Propose shared changes upstream and keep project guidance here.
Set `tool` to the absolute path of the reviewed checkout's `scripts/sync.sh` and `revision` to the reviewed full commit ID.
From this repository root preview with `"$tool" --revision "$revision"`.
Review the plan, apply with `"$tool" --revision "$revision" --apply` and repeat the preview.
Keep the default layout without `--harness` and commit the managed files and lock together.
