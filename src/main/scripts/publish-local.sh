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

# Personal Docker Hub trials use the caller's Docker login only.
set -euo pipefail
cd "$(dirname "$0")"

push=false
if [[ ${1:-} == --push ]]; then
    push=true
    shift
fi
if [[ $# != 2 || ! $1 =~ ^[a-z0-9][a-z0-9_-]*/[a-z0-9][a-z0-9._-]*$ ||
      $1 == apache/* || ! $2 =~ ^[0-9]+\.[0-9]+\.[0-9]+-trial\.[0-9]+$ ]]; then
    echo 'Usage: ./src/main/scripts/publish-local.sh [--push] ACCOUNT/REPOSITORY X.Y.Z-trial.N' >&2
    exit 2
fi

target="docker.io/$1:$2"
echo "Personal trial: $target"
if "$push"; then
    # A public repository is needed for anonymous pulls. Fail closed on API errors.
    url="https://hub.docker.com/v2/repositories/$1"
    curl -fsS "$url/" >/dev/null
    status=$(curl -sS -o /dev/null -w '%{http_code}' "$url/tags/$2/")
    if [[ $status != 404 ]]; then
        echo "Cannot confirm $target is unused (HTTP $status). Choose a fresh trial version." >&2
        exit 1
    fi
fi

# Complete both checks before writing anything to Docker Hub.
for arch in amd64 arm64; do
    docker buildx build --platform "linux/$arch" --load -t "$target-$arch" ../docker
    docker run --platform "linux/$arch" --rm --network none -i "$target-$arch" bash < smoke.sh
    docker run --platform "linux/$arch" --rm --network none --user root "$target-$arch" \
        test ! -e /root/.m2/repository/org/apache/causeway
done

if ! "$push"; then
    echo "Both platforms checked locally. Repeat with --push to publish $target."
    exit 0
fi

docker push "$target-amd64"
docker push "$target-arm64"
docker buildx imagetools create -t "$target" "$target-amd64" "$target-arm64"
digest=$(docker buildx imagetools inspect "$target" --format '{{.Manifest.Digest}}')
[[ $digest =~ ^sha256:[0-9a-f]{64}$ ]]
pin="docker.io/$1@$digest"
anonymous=$(mktemp -d)
trap 'rm -rf "$anonymous"' EXIT
DOCKER_CONFIG="$anonymous" docker buildx imagetools inspect "$pin"
echo "Public trial image: $pin"
