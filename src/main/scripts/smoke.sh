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

# Run inside the built image without a network or any host caches.
set -euo pipefail
test "$(id -u)" -ne 0
test -w "$HOME"
test ! -e "$HOME/.m2/repository/org/apache/causeway"
mvn --version | tee /tmp/maven-version
maven=$(awk '/^Apache Maven / {print $3}' /tmp/maven-version)
if ! [[ $maven =~ ^3[.][0-9]+[.][0-9]+$ ]] || ! dpkg --compare-versions "$maven" ge 3.9.12; then
    echo "Expected Maven 3.9.12 or later in the 3.x line, found $maven" >&2
    exit 1
fi
grep -E '^Java version: 21[.]' /tmp/maven-version
javac -version | grep -E '^javac 21[.]'
node -v | grep -E '^v26[.]'
npm -v | grep -E '^11[.]'
git --version
python3 --version | grep -E '^Python 3[.]'

shopt -s nullglob
browser=("${PLAYWRIGHT_BROWSERS_PATH:?}"/chromium_headless_shell-*/*/chrome-headless-shell)
if [[ ${#browser[@]} != 1 ]]; then
    echo "Expected exactly one Chromium headless shell, found ${#browser[@]}" >&2
    exit 1
fi
"${browser[0]}" --version
# Only a static data URI is opened in this disposable, offline smoke test.
timeout 30 "${browser[0]}" --no-sandbox --disable-gpu --dump-dom 'data:text/html,<p>causeway</p>' | grep -F '<p>causeway</p>'
