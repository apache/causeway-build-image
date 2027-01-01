#  Licensed to the Apache Software Foundation (ASF) under one
#  or more contributor license agreements.  See the NOTICE file
#  distributed with this work for additional information
#  regarding copyright ownership.  The ASF licenses this file
#  to you under the Apache License, Version 2.0 (the
#  "License"); you may not use this file except in compliance
#  with the License.  You may obtain a copy of the License at
#
#    http://www.apache.org/licenses/LICENSE-2.0
#
#  Unless required by applicable law or agreed to in writing,
#  software distributed under the License is distributed on an
#  "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY
#  KIND, either express or implied.  See the License for the
#  specific language governing permissions and limitations
#  under the License.

"""Check the installed image without reading a project or contacting services."""

import json
import os
import platform
import re
import shutil
import subprocess
import tempfile
from pathlib import Path


# Only capture numeric versions. Never copy raw tool output into evidence.
VERSION = r"([0-9]{1,6}(?:\.[0-9]{1,6}){1,3})"
# Executable, version arguments, banner prefix and required version components.
PROBES = {
    "java": (["java", "-version"], r'(?:openjdk|java) version "', (21,)),
    "javac": (["javac", "-version"], "javac ", (21,)),
    "maven": (["mvn", "--version"], "Apache Maven ", (3,)),
    "node": (["node", "--version"], "v", (26,)),
    "npm": (["npm", "--version"], "", (11,)),
    "python": (["python3", "--version"], "Python ", (3,)),
    "git": (["git", "--version"], "git version ", ()),
    "groovy": (["groovy", "--version"], "Groovy Version: ", (3,)),
    "pandoc": (["pandoc", "--version"], "pandoc ", (3,)),
    "jq": (["jq", "--version"], "jq-", ()),
    "antora-cli": (["antora", "--version"], "@antora/cli: ", (3, 1)),
    "antora-site-generator": (["antora", "--version"], "@antora/site-generator: ", (3, 1)),
    "dos2unix": (["dos2unix", "--version"], "dos2unix ", ()),
    "curl": (["curl", "-q", "--version"], "curl ", ()),
    "unzip": (["unzip", "-v"], "UnZip ", ()),
    "svn": (["svn", "--version", "--quiet"], "", ()),
    "gpg": (["gpg", "--no-options", "--version"], r"gpg \(GnuPG\) ", ()),
}
PACKAGES = {"serve": (13,), "asciidoctor-kroki": (0, 17)}


def result(version=None, error=None):
    return {"ok": error is None, "version": version, "error": error}


def check(name, text, prefix, required):
    suffix = r'"(?=\s|$)' if name == "java" else r"(?=\s|$)"
    match = re.search("^" + prefix + VERSION + suffix, text, re.MULTILINE)
    if not match:
        return result(error="unreadable")
    version = match[1]
    parts = tuple(map(int, version.split(".")))
    supported = parts[:len(required)] == required
    if name == "maven":
        supported &= len(parts) == 3 and parts >= (3, 9, 12)
        supported &= bool(re.search(r"^Java version: 21\.", text, re.MULTILINE))
    return result(version, None if supported else "unsupported")


def probe(name, command, prefix, required):
    try:
        output = subprocess.check_output(command, stdin=subprocess.DEVNULL,
                                         stderr=subprocess.STDOUT, timeout=30)
    except FileNotFoundError:
        return result(error="missing")
    except subprocess.TimeoutExpired:
        return result(error="timeout")
    except (OSError, subprocess.CalledProcessError):
        return result(error="unreadable")
    return check(name, output.decode("utf-8", errors="replace"), prefix, required)


def package(name, required):
    # serve --version attempts a network update check. Read locked metadata instead.
    if name == "serve" and not shutil.which("serve"):
        return result(error="missing")
    manifest = Path("/opt/docs/node_modules", name, "package.json")
    try:
        version = json.loads(manifest.read_text())["version"]
    except FileNotFoundError:
        return result(error="missing")
    except (OSError, ValueError, KeyError, TypeError):
        return result(error="unreadable")
    if not isinstance(version, str) or not re.fullmatch(VERSION, version):
        return result(error="unreadable")
    return check(name, version, "", required)


def main():
    arch = {"x86_64": "amd64", "aarch64": "arm64"}.get(platform.machine())
    system = f"linux/{arch}" if arch and platform.system() == "Linux" else "unsupported"
    with tempfile.TemporaryDirectory() as home:
        os.environ.update(HOME=home, GNUPGHOME=home, LC_ALL="C.UTF-8")
        os.chdir(home)
        tools = {name: probe(name, *args) for name, args in PROBES.items()}
        tools.update({name: package(name, required) for name, required in PACKAGES.items()})
    ok = system != "unsupported" and all(item["ok"] for item in tools.values())
    print(json.dumps({"schema": 1, "platform": system, "ok": ok, "tools": tools}))
    return 0 if ok else 1


if __name__ == "__main__":
    raise SystemExit(main())
