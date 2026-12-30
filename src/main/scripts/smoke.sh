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
grep -F 'Apache Maven 3.9.13 ' /tmp/maven-version
grep -F 'Java version: 21.' /tmp/maven-version
test "$(node -v)" = v26.15.1
test "$(npm -v)" = 11.21.3
git --version
python3 --version
browser=(/ms-playwright/chromium_headless_shell-1243/*/chrome-headless-shell)
"${browser[0]}" --version
# Only a static data URI is opened in this disposable, offline smoke test.
timeout 30 "${browser[0]}" --no-sandbox --disable-gpu --dump-dom 'data:text/html,<p>causeway</p>' | grep -F '<p>causeway</p>'
