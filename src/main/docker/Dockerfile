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
#

FROM maven:3.10.2-eclipse-temurin-27@sha256:f290c21ed5f807f94c4d9cb4bfd7d73fa2be3b3905ee508130352935eea0e23f AS maven
FROM node:26-bookworm-slim@sha256:91800df00693b328158b9ed5ed77eb28d63afdba500fed37789eed57dc17e214 AS node

WORKDIR /opt/docs
COPY docs/package*.json ./
RUN npm ci --omit=dev --ignore-scripts --no-fund --no-audit

# The viewer installs its matching browser at test time.
FROM eclipse-temurin:21-jdk-noble@sha256:94b1944cddd1829ecf6adec6f7b0dd9eb8727320d91309cf053ee9429baf5630
LABEL org.opencontainers.image.source="https://github.com/apache/causeway-build-image"

RUN apt-get update \
 && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      bash ca-certificates git libatomic1 python3 \
      curl dos2unix gpg jq pandoc subversion unzip \
      fonts-liberation fonts-noto-color-emoji fonts-unifont \
      libasound2t64 libatk-bridge2.0-0t64 libatk1.0-0t64 libatspi2.0-0t64 \
      libcairo2 libcups2t64 libdbus-1-3 libdrm2 libgbm1 libglib2.0-0t64 \
      libnspr4 libnss3 libpango-1.0-0 libx11-6 libxcb1 libxcomposite1 \
      libxdamage1 libxext6 libxfixes3 libxkbcommon0 libxrandr2 \
 && rm -rf /var/lib/apt/lists/* \
 && useradd --create-home --shell /bin/bash builder

ARG GROOVY_VERSION=3.0.25
ARG GROOVY_SHA512=8c499c71028cec5615004ba763d481c40d58579ffe5078cbf8cf2aea2e0fa6e82306fcdc173884734b07da63bc77e466d95da4c19ccea3d6ace4be2a60440ab7
RUN curl -fsSL --retry 3 "https://repo.maven.apache.org/maven2/org/codehaus/groovy/groovy-binary/$GROOVY_VERSION/groovy-binary-$GROOVY_VERSION.zip" -o /tmp/groovy.zip \
 && echo "$GROOVY_SHA512  /tmp/groovy.zip" | sha512sum -c - \
 && unzip -q /tmp/groovy.zip -d /opt \
 && mv "/opt/groovy-$GROOVY_VERSION" /opt/groovy \
 && rm /tmp/groovy.zip

COPY --from=node /opt/docs /opt/docs
COPY --from=maven /usr/share/maven /usr/share/maven
COPY --from=node /usr/local/bin/node /usr/local/bin/node
COPY --from=node /usr/local/lib/node_modules/npm /usr/local/lib/node_modules/npm
ENV PATH=/opt/groovy/bin:/usr/share/maven/bin:$PATH \
    HOME=/home/builder
RUN ln -sf /usr/local/lib/node_modules/npm/bin/npm-cli.js /usr/local/bin/npm \
 && ln -sf /usr/local/lib/node_modules/npm/bin/npx-cli.js /usr/local/bin/npx \
 && ln -s /opt/docs/node_modules/.bin/serve /usr/local/bin/serve \
 && printf '%s\n' '#!/bin/sh' 'NODE_PATH=/opt/docs/node_modules exec /opt/docs/node_modules/.bin/antora "$@"' > /usr/local/bin/antora \
 && chmod 755 /usr/local/bin/antora \
 && install -d -o builder -g builder "$HOME/.cache"
COPY commands/*.py /opt/causeway/
COPY --chmod=755 commands/causeway-build /usr/local/bin/causeway-build
USER builder
WORKDIR /home/builder
CMD ["bash"]
