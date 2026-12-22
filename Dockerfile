# syntax=docker/dockerfile:1

##
## Build
##
FROM --platform=$BUILDPLATFORM golang:1.27-alpine AS build

ARG TARGETOS
ARG TARGETARCH
ARG NAME
ARG VERSION
ARG REVISION
ARG ADDITIONAL_BUILD_PARAMS
ARG SKIP_LICENSES_REPORT=false
ARG VERSION=unknown
ARG REVISION=unknown

WORKDIR /app

RUN apk add --no-cache make
COPY go.mod ./
COPY go.sum ./
RUN go mod download

COPY . .

RUN CGO_ENABLED=0 GOOS=$TARGETOS GOARCH=$TARGETARCH go build \
    -ldflags="\
    -X 'github.com/steadybit/extension-kit/extbuild.ExtensionName=${NAME}' \
    -X 'github.com/steadybit/extension-kit/extbuild.Version=${VERSION}' \
    -X 'github.com/steadybit/extension-kit/extbuild.Revision=${REVISION}'" \
    -o ./extension \
    ${ADDITIONAL_BUILD_PARAMS}
RUN make licenses-report

##
## Runtime
##
FROM azul/zulu-openjdk-alpine:26

ARG VERSION=unknown
ARG REVISION=unknown

LABEL "steadybit.com.discovery-disabled"="true"
LABEL "version"="${VERSION}"
LABEL "revision"="${REVISION}"
RUN echo "$VERSION" > /version.txt && echo "$REVISION" > /revision.txt

ENV MIRROR=https://downloads.apache.org/jmeter/binaries
ENV JMETER_VERSION=5.6.3
ENV JMETER_HOME=/opt/apache-jmeter-${JMETER_VERSION}
ENV JMETER_BIN=${JMETER_HOME}/bin
ENV PATH=${JMETER_BIN}:$PATH

## Installing dependencies
# The CI passes the build date as APT_REFRESH, so rebuilding the same commit on a later day refreshes the OS packages.
ARG APT_REFRESH
RUN apk add --update --no-cache coreutils bash procps wget && apk upgrade --no-cache

# Installing jmeter
ADD ${MIRROR}/apache-jmeter-${JMETER_VERSION}.tgz /tmp/
ADD ${MIRROR}/apache-jmeter-${JMETER_VERSION}.tgz.sha512 /tmp/
RUN mkdir -p /opt/ && cd /tmp/ \
 && sha512sum -c apache-jmeter-${JMETER_VERSION}.tgz.sha512 \
 && tar x -z -f apache-jmeter-${JMETER_VERSION}.tgz -C /opt \
 && rm -R -f apache* \
 && rm --recursive --force  ${JMETER_HOME}/docs \
 && chmod +x ${JMETER_HOME}/bin/*.sh

# Fix CVE-2025-48924: Replace vulnerable commons-lang3 with fixed version - remove after jmeter version with updated commons-lang3 is released
RUN cd /tmp \
 && rm -f ${JMETER_HOME}/lib/commons-lang3-*.jar \
 && wget --secure-protocol=TLSv1_2 --max-redirect=0 -q https://repo1.maven.org/maven2/org/apache/commons/commons-lang3/3.18.0/commons-lang3-3.18.0.jar -O ${JMETER_HOME}/lib/commons-lang3-3.18.0.jar

# Fix jackson 2.16.1 CVEs (e.g. CVE-2026-110879, CVE-2026-142546): replace with jackson 2.23 (jmeter master is on 2.22, which has no fix for CVE-2026-142546) - remove after jmeter version with updated jackson is released
RUN cd ${JMETER_HOME}/lib \
 && rm -f jackson-annotations-*.jar jackson-core-*.jar jackson-databind-*.jar \
 && wget --secure-protocol=TLSv1_2 --max-redirect=0 -q \
    https://repo1.maven.org/maven2/com/fasterxml/jackson/core/jackson-annotations/2.23/jackson-annotations-2.23.jar \
    https://repo1.maven.org/maven2/com/fasterxml/jackson/core/jackson-core/2.23.1/jackson-core-2.23.1.jar \
    https://repo1.maven.org/maven2/com/fasterxml/jackson/core/jackson-databind/2.23.1/jackson-databind-2.23.1.jar \
 && printf '%s\n' \
    "e5b60c3088e0887b290ff9226394354589a1dad583743944b7f5538661056b4c  jackson-annotations-2.23.jar" \
    "1c12e69c46a89eef0d503b7e34bf9c9571e7e1d1b01e700b64bfea6f09c9b0c2  jackson-core-2.23.1.jar" \
    "cf26cec378c03dd1608031508327240b1c639d12d0a9d1570120ce4c5e3cfb14  jackson-databind-2.23.1.jar" \
  | sha256sum -c -

# Fix netty CVEs (e.g. CVE-2026-147407, CVE-2026-75595): the neo4j driver of the bolt sampler shades netty 4.1.104 in 4.4.13.
# Replace with the last 4.4 driver (netty 4.1.142), API-compatible with jmeter 5.6.3's bolt sampler (jmeter master is on driver 6)
# - remove after jmeter version with updated neo4j driver is released
RUN cd ${JMETER_HOME}/lib \
 && rm -f neo4j-java-driver-*.jar \
 && wget --secure-protocol=TLSv1_2 --max-redirect=0 -q \
    https://repo1.maven.org/maven2/org/neo4j/driver/neo4j-java-driver/4.4.28/neo4j-java-driver-4.4.28.jar \
 && echo "b80dac01a32b1fa2509ded9d56e6b6dc9235569ac229c8d6bca3e7f407fcdf4b  neo4j-java-driver-4.4.28.jar" \
  | sha256sum -c -

# Setup user
ARG USERNAME=steadybit
ARG USER_UID=10000
RUN adduser -u $USER_UID -D $USERNAME
USER $USER_UID

# Check installation
RUN jmeter --version

WORKDIR /

COPY --from=build /app/extension /extension
COPY --from=build /app/licenses /licenses

EXPOSE 8087
EXPOSE 8088

ENTRYPOINT ["/extension"]
