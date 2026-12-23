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

# Fix jackson 2.16.1 CVEs (e.g. CVE-2026-110879): replace with jackson 2.22 (as on jmeter master) - remove after jmeter version with updated jackson is released
RUN cd ${JMETER_HOME}/lib \
 && rm -f jackson-annotations-*.jar jackson-core-*.jar jackson-databind-*.jar \
 && wget --secure-protocol=TLSv1_2 --max-redirect=0 -q \
    https://repo1.maven.org/maven2/com/fasterxml/jackson/core/jackson-annotations/2.22/jackson-annotations-2.22.jar \
    https://repo1.maven.org/maven2/com/fasterxml/jackson/core/jackson-core/2.22.4/jackson-core-2.22.4.jar \
    https://repo1.maven.org/maven2/com/fasterxml/jackson/core/jackson-databind/2.22.4/jackson-databind-2.22.4.jar \
 && printf '%s\n' \
    "21ddb598807d3a51a876704eb979d9296e1c6a6f47ab1826ff88c6d6a127a2d0  jackson-annotations-2.22.jar" \
    "2d30c375cddea9657a1e1ef97547a2694b663b355facb4de53a097782b312d1a  jackson-core-2.22.4.jar" \
    "d4cbf8947087f305869826801913abdc50735a1fab2074a1993e7bc67ca974a3  jackson-databind-2.22.4.jar" \
  | sha256sum -c -

# Fix Groovy scripts on Java 26: jmeter's bundled groovy 3.0.20 fails with "Unsupported class file major version 70".
# Replace with groovy 5.1 (as on jmeter master) - remove after jmeter version with updated groovy is released
WORKDIR ${JMETER_HOME}/lib
RUN rm -f groovy-*.jar \
 && for m in groovy groovy-datetime groovy-dateutil groovy-jmx groovy-json \
             groovy-jsr223 groovy-sql groovy-templates groovy-xml; do \
      wget --secure-protocol=TLSv1_2 --max-redirect=0 -q \
        "https://repo1.maven.org/maven2/org/apache/groovy/${m}/5.1.4/${m}-5.1.4.jar"; \
    done \
 && printf '%s\n' \
    "eb2f47f81d0ee2aba99902034b53ab609d8d1e9b6b37c1f605618a4b54b89c81  groovy-5.1.4.jar" \
    "beb1b97a22ea2000a30de9c3853df9e0518ed4e739b8668c0cafe15d8481f1c3  groovy-datetime-5.1.4.jar" \
    "049fbb3fd0188b41d4adec3da43aa16eadcb36dbbe1db47723b287d9b13c3016  groovy-dateutil-5.1.4.jar" \
    "a0050d3346170a6a9f7e468289e2f8b103b30b81bc34787564a18d218e80be6a  groovy-jmx-5.1.4.jar" \
    "5ebac47c53b31913a4bb1d40705b227f2d3ec66bdfb377de4e2cdb10e928eb2a  groovy-json-5.1.4.jar" \
    "e3bbe90e1aca603f7180ed35d08c9e9f86d3416c9f0ffdc0b7fa000f4210d839  groovy-jsr223-5.1.4.jar" \
    "d842bf9f4614421b9f94ad0d1c213ef6ef6191fbb856b2e387c36c40970fddc8  groovy-sql-5.1.4.jar" \
    "450f13524287a02f58bd4b92df69781d5c5ba315981964ba9f42fb5a7f6e5aa1  groovy-templates-5.1.4.jar" \
    "2f8b0ef78c8180dd5ecee6d7ed836f1e5f8324b2e3f8d31a22d6e920f04fa00c  groovy-xml-5.1.4.jar" \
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
