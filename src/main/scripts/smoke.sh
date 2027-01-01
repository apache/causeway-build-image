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
# Use the same version policy as the workspace's installed diagnostic.
python3 - <<'PYTHON'
import json
import os
import platform
import subprocess
import sys
import tempfile
from pathlib import Path
from unittest.mock import patch

sys.path.insert(0, "/opt/causeway")
import doctor

command = ["causeway-build", "v1", "doctor"]
report = json.loads(subprocess.check_output(command, stdin=subprocess.DEVNULL))
print(json.dumps(report))
expected = set("java javac maven node npm git python groovy pandoc jq antora-cli antora-site-generator asciidoctor-kroki serve dos2unix curl unzip svn gpg".split())
assert report["schema"] == 1 and report["ok"] is True
assert report["platform"] == {"aarch64": "linux/arm64", "x86_64": "linux/amd64"}[platform.machine()]
assert set(report["tools"]) == expected
for tool in report["tools"].values():
    assert tool["ok"] is True and tool["version"] and tool["error"] is None

def banner(name, text):
    return doctor.check(name, text, *doctor.PROBES[name][1:])

assert banner("maven", "Apache Maven 3.9.12\nJava version: 21.0.1")["ok"]
for version, java in [("3.9.11", 21), ("4.0.0", 21), ("3.10.2", 17)]:
    assert banner("maven", f"Apache Maven {version}\nJava version: {java}.0.1")["error"] == "unsupported"
assert banner("java", 'openjdk version "21.0.1"')["ok"]
assert banner("node", "v26.0.0-private")["error"] == "unreadable"
assert doctor.probe("git", ["/missing/git"], "", ())["error"] == "missing"
with patch.object(subprocess, "check_output", side_effect=subprocess.TimeoutExpired("test", 30)):
    assert doctor.probe("node", *doctor.PROBES["node"])["error"] == "timeout"

with tempfile.TemporaryDirectory() as tmp:
    fake = Path(tmp, "jq")
    fake.write_text("#!/bin/sh\necho secret-fixture >&2\nexit 1\n")
    fake.chmod(0o755)
    failed = subprocess.run(command, stdin=subprocess.DEVNULL, capture_output=True,
                            env=dict(os.environ, PATH=tmp + ":" + os.environ["PATH"]))
    assert failed.returncode == 1 and b"secret-fixture" not in failed.stdout + failed.stderr
    report = json.loads(failed.stdout)
    assert report["ok"] is False and report["tools"]["jq"]["error"] == "unreadable"
    assert report["tools"]["svn"]["ok"]
PYTHON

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
for args in 'v1 doctor core' 'v2 doctor' 'v2 verify core' 'v1 deploy core' 'v1 verify unknown'; do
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
