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

# Fix CVE-2024-47072 (xstream), CVE-2024-57699 (json-smart), CVE-2026-84939 (freemarker), CVE-2026-75140 (jsoup) and CVE-2025-66453 (rhino):
# replace with the fixed patch releases - remove after jmeter version with updated libraries is released
RUN cd ${JMETER_HOME}/lib \
 && rm -f xstream-*.jar json-smart-*.jar accessors-smart-*.jar freemarker-*.jar jsoup-*.jar rhino-*.jar \
 && wget --secure-protocol=TLSv1_2 --max-redirect=0 -q \
    https://repo1.maven.org/maven2/com/thoughtworks/xstream/xstream/1.4.21/xstream-1.4.21.jar \
    https://repo1.maven.org/maven2/net/minidev/json-smart/2.5.2/json-smart-2.5.2.jar \
    https://repo1.maven.org/maven2/net/minidev/accessors-smart/2.5.2/accessors-smart-2.5.2.jar \
    https://repo1.maven.org/maven2/org/freemarker/freemarker/2.3.35/freemarker-2.3.35.jar \
    https://repo1.maven.org/maven2/org/jsoup/jsoup/1.23.2/jsoup-1.23.2.jar \
    https://repo1.maven.org/maven2/org/mozilla/rhino/1.7.14.1/rhino-1.7.14.1.jar \
 && printf '%s\n' \
    "f56586f3de59ae2a49430acbc9f27942b8c5cebec9245c869fae7136733333ec  xstream-1.4.21.jar" \
    "4fbdedb0105cedc7f766b95c297d2e88fb6a560da48f3bbaa0cc538ea8b7bf71  json-smart-2.5.2.jar" \
    "9b8a7bc43861d6156c021166d941fb7dddbe4463e2fa5ee88077e4b01452a836  accessors-smart-2.5.2.jar" \
    "0fac87dddd78f1223139e8ef88e819c7f483c0a3835cdf5982ad5e4576d1d896  freemarker-2.3.35.jar" \
    "e9d8c856856680427f096d156f02a414289985c930998fcb519ce5be39b42003  jsoup-1.23.2.jar" \
    "407d4af6521494061d86b208e99804e0bf5c2fa38449c48f24b2f5a7154b4d8d  rhino-1.7.14.1.jar" \
  | sha256sum -c -

# Fix CVE-2022-44729: replace batik 1.16 with 1.17 (lets-plot-batik and platf-batik-jvm are no batik artifacts and stay)
# - remove after jmeter version with updated batik is released
RUN cd ${JMETER_HOME}/lib \
 && rm -f batik-*.jar \
 && wget --secure-protocol=TLSv1_2 --max-redirect=0 -q \
    https://repo1.maven.org/maven2/org/apache/xmlgraphics/batik-anim/1.17/batik-anim-1.17.jar \
    https://repo1.maven.org/maven2/org/apache/xmlgraphics/batik-awt-util/1.17/batik-awt-util-1.17.jar \
    https://repo1.maven.org/maven2/org/apache/xmlgraphics/batik-bridge/1.17/batik-bridge-1.17.jar \
    https://repo1.maven.org/maven2/org/apache/xmlgraphics/batik-codec/1.17/batik-codec-1.17.jar \
    https://repo1.maven.org/maven2/org/apache/xmlgraphics/batik-constants/1.17/batik-constants-1.17.jar \
    https://repo1.maven.org/maven2/org/apache/xmlgraphics/batik-css/1.17/batik-css-1.17.jar \
    https://repo1.maven.org/maven2/org/apache/xmlgraphics/batik-dom/1.17/batik-dom-1.17.jar \
    https://repo1.maven.org/maven2/org/apache/xmlgraphics/batik-ext/1.17/batik-ext-1.17.jar \
    https://repo1.maven.org/maven2/org/apache/xmlgraphics/batik-gvt/1.17/batik-gvt-1.17.jar \
    https://repo1.maven.org/maven2/org/apache/xmlgraphics/batik-i18n/1.17/batik-i18n-1.17.jar \
    https://repo1.maven.org/maven2/org/apache/xmlgraphics/batik-parser/1.17/batik-parser-1.17.jar \
    https://repo1.maven.org/maven2/org/apache/xmlgraphics/batik-script/1.17/batik-script-1.17.jar \
    https://repo1.maven.org/maven2/org/apache/xmlgraphics/batik-shared-resources/1.17/batik-shared-resources-1.17.jar \
    https://repo1.maven.org/maven2/org/apache/xmlgraphics/batik-svg-dom/1.17/batik-svg-dom-1.17.jar \
    https://repo1.maven.org/maven2/org/apache/xmlgraphics/batik-svggen/1.17/batik-svggen-1.17.jar \
    https://repo1.maven.org/maven2/org/apache/xmlgraphics/batik-transcoder/1.17/batik-transcoder-1.17.jar \
    https://repo1.maven.org/maven2/org/apache/xmlgraphics/batik-util/1.17/batik-util-1.17.jar \
    https://repo1.maven.org/maven2/org/apache/xmlgraphics/batik-xml/1.17/batik-xml-1.17.jar \
 && printf '%s\n' \
    "67d9d691ecec857ac3628fbd2167c201940d3c4b65ab7386484ac730cb8cf9ea  batik-anim-1.17.jar" \
    "7fe38f9451eb94575214323261c8192b63f1dfd2610659255fbbbbfde94a2a66  batik-awt-util-1.17.jar" \
    "3bd027e19a0be2496c2c3950152525c91461a7d081edbd828bb3d2d269ec5870  batik-bridge-1.17.jar" \
    "6434a48717b69f05986866653e75d52840f812cd2bc27a5bf5d88aee95e4121f  batik-codec-1.17.jar" \
    "75db00180bde4ef5caee3916d6f65e5045051d59cf51d57e673c03969d7bbbcd  batik-constants-1.17.jar" \
    "dcf9a902bd0c4b1a84ac0561d7b66052bc93381c4923a5bc5602290c1c82b779  batik-css-1.17.jar" \
    "f242ddb05b268b15ff055d1d1aaf2dc9c3418e842ba806731408a984d4e3240c  batik-dom-1.17.jar" \
    "8267fc60b4a5b0f2afa7dcfdad40beb0e723d6a19b66b8e24bc37c2ec6dc5450  batik-ext-1.17.jar" \
    "93f4e4a844cafc5b3d5731a299bc00cf14404026ddcb1d749d29ca79486b4b90  batik-gvt-1.17.jar" \
    "d5a64680363e7b36b3f28c34a3a536d76e847f77cec0740aab7c799a67b52d8b  batik-i18n-1.17.jar" \
    "5e448bbfaf6127567f41f698ee25ad79b844363071c12d1175896c78891717d7  batik-parser-1.17.jar" \
    "2ccbb4bd6d5a630fb7d26f0dd3118d4742f7bae0e972ee672130e803f672950c  batik-script-1.17.jar" \
    "5d74182b9ca19ecd8d4814f2ff4b42a4aeea6e18977e905cc84e8a6f81940c9f  batik-shared-resources-1.17.jar" \
    "19347218a490670c4b9d2cd15a45155c1af9f41e77f7eada99eb94dbb90be8e3  batik-svg-dom-1.17.jar" \
    "108f725ffe135dca566d925f3ace26a5f80399f288ca190561805dec28005d63  batik-svggen-1.17.jar" \
    "1f69e986b46e91f707cf13143f4e2e930b9f60a697858dbabdbab5cb86cd5a0f  batik-transcoder-1.17.jar" \
    "a1e4f743c8b80ac682edd4b397faa4ac42de591343036324c80ee8f22973c976  batik-util-1.17.jar" \
    "fbcc2300066ac4042876c52c327acdf0b515962f1690400ed7a78ed2c0d4c1b4  batik-xml-1.17.jar" \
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
