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

# Exercise release tooling from a fresh project without downloads or credentials.
(
    cd "$(mktemp -d)"
    printf '%s\n' '<licenseSummary><dependencies><dependency><artifactId>example</artifactId></dependency></dependencies></licenseSummary>' > licenses.xml
    groovy -e 'assert new XmlSlurper().parse(new File("licenses.xml")).dependencies.dependency.artifactId.text() == "example"'
    echo '<strong>Causeway</strong>' | pandoc --wrap=none -f html -t asciidoc | grep -Fx '*Causeway*'
    echo '{"issues":[{"key":"CAUSEWAY-4087"}]}' | jq -e '.issues[0].key == "CAUSEWAY-4087"'
    printf 'preview\r\n' | dos2unix | grep -Fx preview

    mkdir -p source/modules/ROOT/pages
    printf 'name: example\nversion: "1"\n' > source/antora.yml
    printf '= Example\n\nCauseway preview fixture\n' > source/modules/ROOT/pages/index.adoc
    git init -q -b main source
    git -C source add .
    git -C source -c user.email=test@example.org -c user.name=Fixture commit -qm fixture
    python3 - <<'PYTHON'
from zipfile import ZipFile

with ZipFile("ui.zip", "w") as ui:
    ui.writestr("layouts/default.hbs", "<html><body>{{{page.contents}}}</body></html>")
PYTHON
    unzip -p ui.zip layouts/default.hbs | grep -F page.contents
    cat > playbook.yml <<'YAML'
site:
  title: Example
content:
  sources:
    - url: ./source
      branches: main
ui:
  bundle:
    url: ./ui.zip
asciidoc:
  extensions:
    - asciidoctor-kroki
YAML
    antora --log-failure-level error playbook.yml
    grep -F 'Causeway preview fixture' build/site/example/1/index.html
)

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

# Exercise the installed commands offline in both verification and publication.
test "$(causeway-build --interface)" = 1
causeway-build --help
for args in 'v2 verify core' 'v1 deploy core' 'v1 verify unknown'; do
    if causeway-build $args; then exit 1; fi
done
export PATH="$(mktemp -d):$PATH"
cat > "${PATH%%:*}/mvn" <<'MVN'
#!/bin/bash
case "$*" in
    *help:evaluate*) echo 5.24.0 ;;
    *"${FAIL_GOAL:-never}"*) exit 42 ;;
    *-Pviewer-webcomponents*validate*) echo '[INFO] --- < org.apache.causeway:causeway-viewer-webcomponents > ---' ;;
    *-Pviewer-webcomponents*"clean verify"*) cat results.log ;;
esac
MVN
chmod +x "${PATH%%:*}/mvn"
cd "$(mktemp -d)"
python3 - <<'PYTHON'
import os
from io import BytesIO
from pathlib import Path
import subprocess
import tarfile


def invoke(command, data, status=0, **kwargs):
    result = subprocess.run(command, input=data, capture_output=True, **kwargs)
    assert result.returncode == status, (command, result.returncode, result.stderr, result.stdout[:500])
    return result.stdout if not status else result.stderr


def entry(path, stage=0):
    return f"100644 {'a'*40} {stage}\t{path}\0".encode()


stage = ["python3", "-I", "/opt/causeway/stage.py", "core"]
Path("tracked file").write_text("edited")
Path("untracked").write_text("sentinel")
Path("escape").symlink_to("/tmp")
records = entry("tracked file") + entry("deleted") + entry(".build/marker") + b"\0"
data = invoke(stage, records)
with tarfile.open(fileobj=BytesIO(data)) as archive:
    assert archive.getnames() == ["tracked file", ".build/install-ready"]
    assert archive.extractfile("tracked file").read() == b"edited"
for bad in [records[:-1], entry("a", 2)+b"\0", entry("../file")+b"\0",
            entry("escape/file")+b"\0", entry("escape")+b"\0"]:
    invoke(stage, bad, 1)


def build(scope="viewer", status=0, action="verify", **kwargs):
    buffer = BytesIO()
    with tarfile.open(fileobj=buffer, mode="w") as archive:
        archive.add(".")
    return invoke(["causeway-build", "v1", action, scope], buffer.getvalue(), status, **kwargs)


build("core")
assert b"Incomplete install" in build("core", 1, "install")
for goal, phase in [("install", "bootstrap"), ("validate", "validation"), ("clean verify", "verification")]:
    assert ("failed during " + phase).encode() in build("core", 42, env=dict(os.environ, FAIL_GOAL=goal))

suites = Path("scripts/ci/viewer-tests.list")
suites.parent.mkdir(parents=True)
assert b"Missing viewer" in build(status=1)
for invalid in ["", "node a", "node a\njava ../x", "node a\njava x\njava x"]:
    suites.write_text(invalid)
    assert b"failed during inputs" in build(status=1)
suites.write_text("node first\nnode second\njava example\n")
log = Path("results.log")
passed = "[INFO]      [exec] ℹ pass 2\n"
first = "[INFO] --- antrun:3:run (first) @ foundation ---\n" + passed
second = "[INFO] --- antrun:3:run (second) @ example ---\n"
log.write_text(first + second + passed)
assert b"example" in build(status=1)
report = Path("viewers/webcomponents/example/target/surefire-reports/TEST-example.xml")
report.parent.mkdir(parents=True)
report.write_text('<testsuite tests="3" skipped="3"/>')
assert b"example" in build(status=1)
report.write_text('<testsuite tests="3" skipped="1"/>')
assert b"Viewer tests confirmed" in build()
for summary in [first + passed, second + passed, first + second + "[exec] ℹ pass 0\n[INFO] --- unrelated ---\n" + passed]:
    log.write_text(summary)
    assert b"failed during viewer-tests" in build(status=1)
PYTHON
