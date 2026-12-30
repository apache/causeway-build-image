#!/usr/bin/env bash
#
# Licensed to the Apache Software Foundation (ASF) under one
# or more contributor license agreements.  See the NOTICE file
# distributed with this work for additional information
# regarding copyright ownership.  The ASF licenses this file
# to you under the Apache License, Version 2.0 (the
# "License"); you may not use this file except in compliance
# with the License.  You may obtain a copy of the License at
#
#       https://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing,
# software distributed under the License is distributed on an
# "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY
# KIND, either express or implied.  See the License for the
# specific language governing permissions and limitations
# under the License.
set -euo pipefail

usage() {
    echo "Usage: $0 -v X.Y.Z [-p]"
    echo "Preview an annotated release tag. Add -p to create and push it to origin."
}
die() { echo "$*" >&2; exit 1; }

version=
push=false
while getopts ':v:ph' option; do
    case "$option" in
        v) version=$OPTARG ;;
        p) push=true ;;
        h) usage; exit 0 ;;
        *) usage >&2; exit 2 ;;
    esac
done
shift "$((OPTIND - 1))"
if [[ $# != 0 || ! $version =~ ^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$ ]]; then
    usage >&2
    exit 2
fi

cd "$(dirname "$0")/../../.."
tag="v$version"
ref="refs/tags/$tag"
repo=apache/causeway-build-image
[[ $(git branch --show-current) == main ]] || die "Switch to main first."
changes=$(git status --porcelain)
[[ -z $changes ]] || die "Commit or stash local changes first."
target=$(git remote get-url --push --all origin)
case "${target%.git}" in
    "git@github.com:$repo"|"https://github.com/$repo"|"ssh://git@github.com/$repo") ;;
    *) die "Expected origin to push to github.com/$repo." ;;
esac

sha=$(git rev-parse HEAD)
refs=$(git ls-remote --refs origin refs/heads/main "$ref")
[[ $(awk '$2 == "refs/heads/main" {print $1}' <<< "$refs") == "$sha" ]] ||
    die "Local main differs from origin/main. Synchronise and retry."
if git show-ref --verify --quiet "$ref" || grep -Fq "$ref" <<< "$refs"; then
    die "Tag $tag already exists locally or on origin."
fi

echo "$tag on $sha -> $target"
result=$(gh run list --repo "$repo" --workflow verify.yml --branch main --event push \
    --commit "$sha" --limit 1 --json conclusion --jq '.[0].conclusion // ""')
[[ $result == success ]] || die "Verify build image has not passed for $sha. Check https://github.com/$repo/actions/workflows/verify.yml"
if ! "$push"; then
    echo "Preview only. Run $0 -v $version -p to trigger publication."
    exit 0
fi

git tag -a "$tag" "$sha" -m "Build image $version"
git push --no-follow-tags origin "$ref" ||
    die "Check origin before retrying. The local tag $tag was retained."
echo "Follow publication at https://github.com/$repo/actions/workflows/publish.yml"
