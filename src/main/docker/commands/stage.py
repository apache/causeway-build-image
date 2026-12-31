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

"""Read one NUL-terminated git ls-files --stage -z stream per selected tree."""

import os
from pathlib import Path
import sys
import tarfile

VIEWER = Path("viewers/webcomponents")


def stage(archive, root, entries):
    checked = set()
    for entry in entries.split(b"\0"):
        metadata, name = entry.split(b"\t", 1)
        mode, _, index = metadata.split()
        relative = Path(os.fsdecode(name))
        if not relative.parts or relative.is_absolute() or ".." in relative.parts or ".git" in relative.parts:
            sys.exit("Unsafe path in Git index")
        path = root / relative
        if index != b"0":
            sys.exit(f"Resolve the Git conflict in {path} before installing.")
        if mode == b"160000" or relative.parts[0] == ".build":
            continue
        if root == Path(".") and (path == VIEWER or VIEWER in path.parents):
            continue
        if path.parent not in checked:
            if path.parent.resolve() != path.parent.absolute():
                sys.exit(f"Refusing to follow a directory symlink for {path}")
            checked.add(path.parent)
        if path.is_symlink():
            if os.path.isabs(os.readlink(path)) or not path.resolve().is_relative_to(root.absolute()):
                sys.exit(f"Unsafe symlink for {path}")
        elif not path.is_file():
            continue
        archive.add(path, recursive=False)


roots = [Path(".")]
if sys.argv[1] == "viewer":
    roots.append(VIEWER)
sections = sys.stdin.buffer.read().split(b"\0\0")
if len(sections) != len(roots) + 1 or sections[-1] or not all(sections[:-1]):
    sys.exit("Incomplete Git index input")
with tarfile.open(fileobj=sys.stdout.buffer, mode="w|") as archive:
    for root, entries in zip(roots, sections):
        stage(archive, root, entries)
    archive.addfile(tarfile.TarInfo(".build/install-ready"))
