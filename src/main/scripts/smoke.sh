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

# Check the runtime libraries offline without installing a browser or driver.
test -w "$HOME/.cache"
test ! -e "$HOME/.cache/ms-playwright"
test ! -e /ms-playwright
python3 - <<'PYTHON'
from ctypes import CDLL

for library in (
    "libasound.so.2", "libatk-bridge-2.0.so.0", "libcups.so.2", "libgbm.so.1",
    "libnss3.so", "libpango-1.0.so.0", "libXcomposite.so.1", "libXdamage.so.1",
    "libXfixes.so.3", "libxkbcommon.so.0", "libXrandr.so.2",
):
    CDLL(library)
PYTHON
