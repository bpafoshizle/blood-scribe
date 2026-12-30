# syntax=docker/dockerfile:1.7

FROM ubuntu:24.04 AS builder

ARG TARGETARCH
ARG BLOOD_VERSION=0.0.26
ARG BLOOD_SHA256_AMD64=48d8559540831112ae35d5699db990eec5176566eee8e3ac29505fd34e62c1e6
ARG BLOOD_SHA256_ARM64=5dfb7513c951b806aa32caf6c2bfedefd07e509571634624f5f27062ad219870

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates \
    curl \
    git \
    clang \
    lld \
    binutils \
    libopus-dev \
    libcurl4-openssl-dev \
    pkg-config \
    && rm -rf /var/lib/apt/lists/*

RUN set -eux; \
    case "${TARGETARCH}" in \
        amd64) BLOOD_HOST="linux-x86_64"; EXPECTED_SHA="${BLOOD_SHA256_AMD64}" ;; \
        arm64) BLOOD_HOST="linux-arm64"; EXPECTED_SHA="${BLOOD_SHA256_ARM64}" ;; \
        *) echo "Unsupported TARGETARCH: ${TARGETARCH}" >&2; exit 1 ;; \
    esac; \
    ARCHIVE="blood-${BLOOD_VERSION}-${BLOOD_HOST}.tar.gz"; \
    BASE_URL="https://github.com/anomalyco/blood/releases/download/v${BLOOD_VERSION}"; \
    curl -fsSL "${BASE_URL}/${ARCHIVE}" -o "/tmp/${ARCHIVE}"; \
    curl -fsSL "${BASE_URL}/SHA256SUMS.txt" -o /tmp/SHA256SUMS.txt; \
    echo "${EXPECTED_SHA}  /tmp/${ARCHIVE}" | sha256sum -c -; \
    grep "  ${ARCHIVE}\$" /tmp/SHA256SUMS.txt | awk '{print $1 "  /tmp/" $2}' | sha256sum -c -; \
    mkdir -p /opt/blood; \
    tar -xzf "/tmp/${ARCHIVE}" -C /opt/blood; \
    rm -f "/tmp/${ARCHIVE}" /tmp/SHA256SUMS.txt; \
    /opt/blood/blood --version

ENV PATH="/opt/blood:${PATH}"
ENV BLOOD_CC="clang"
ENV BLOOD_CPU="generic"

WORKDIR /src
COPY workspace.blood package.blood package.lock blood-lint.json ./
COPY vendor ./vendor
COPY csrc ./csrc
COPY src ./src

RUN mkdir -p /out \
    && blood pkg fetch \
    && blood check --all-errors \
    && blood lint src/ \
    && blood build blood_scribe.main --release --symbols -o /tmp/blood-scribe.sym

# Verify arm64 binary contains zero Armv8.2 dotprod instructions anywhere and zero
# unguarded Armv8.1 LSE atomic instructions outside libgcc's runtime-dispatched
# __aarch64_* outline-atomic helpers (ensuring baseline Armv8.0-A / Pi 4 safety).
RUN set -eux; \
    if [ "${TARGETARCH}" = "arm64" ]; then \
        DOTPROD_COUNT=$(objdump -d /tmp/blood-scribe.sym | awk '{print $3}' | grep -Ec '^(udot|sdot)$' || true); \
        UNGUARDED_LSE=$(objdump -d /tmp/blood-scribe.sym | awk '/^[0-9a-f]+ <.*>:/{fn=$2} $3 ~ /^(cas|casa|casl|casal|casb|casab|caslb|casalb|cash|casah|caslh|casalh|swp|swpa|swpl|swpal|swpb|swph|ldadd|ldadda|ldaddl|ldaddal|ldaddb|ldaddh|ldclr|ldclra|ldclrl|ldclral|ldeor|ldeora|ldeorl|ldeoral|ldset|ldseta|ldsetl|ldsetal|stadd|staddl|stclr|stclrl|steor|steorl|stset|stsetl)$/ && fn !~ /^<__aarch64_/{c++} END{print c+0}'); \
        echo "arm64 dotprod count: ${DOTPROD_COUNT}, unguarded LSE count: ${UNGUARDED_LSE}"; \
        test "${DOTPROD_COUNT}" -eq 0; \
        test "${UNGUARDED_LSE}" -eq 0; \
    fi; \
    strip -s -o /out/blood-scribe /tmp/blood-scribe.sym; \
    rm -f /tmp/blood-scribe.sym

FROM ubuntu:24.04 AS runtime

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates \
    libopus0 \
    libcurl4t64 \
    && rm -rf /var/lib/apt/lists/* \
    && useradd --system --uid 10001 --home-dir /nonexistent --shell /usr/sbin/nologin scribe

COPY --from=builder /out/blood-scribe /usr/local/bin/blood-scribe

USER scribe
EXPOSE 7474

ENV BLOOD_SCRIBE_BIND=0.0.0.0:7474
ENV BLOOD_SCRIBE_STT_WORKERS=4

ENTRYPOINT ["/usr/local/bin/blood-scribe"]
CMD ["serve"]
