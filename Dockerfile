##
##  zoekt: the trigram index that can list the matching files (off by default)
##

FROM golang:1.26-bookworm AS zoekt
SHELL [ "/bin/bash", "-eo", "pipefail", "-c" ]

ARG ZOEKT_VERSION=7b032f67ffad36d228a7f793ab90c3b1acd920c1
RUN CGO_ENABLED=0 GOBIN=/out go install -trimpath \
        github.com/sourcegraph/zoekt/cmd/zoekt-git-index@${ZOEKT_VERSION} \
        github.com/sourcegraph/zoekt/cmd/zoekt-webserver@${ZOEKT_VERSION}

##
##  Temporary image for installing metacpan packages
##

FROM metacpan/metacpan-base:latest AS builder
SHELL [ "/bin/bash", "-eo", "pipefail", "-c" ]

# copy the cpanfile and cpanfile.snapshot
#   from the current directory to the /cpan directory in the image
    # and install the dependencies using cpm
# we could then reuse the cpanfile and cpanfile.snapshot for testing
WORKDIR /cpan

COPY cpanfile ./
COPY cpanfile.snapshot ./

RUN <<EOT
    cpm install -g \
               --without-test \
               --with-recommends \
               --with-develop \
               --cpanfile cpanfile
EOT

##
##  Runtime image for metacpan-grep-front-end
##

FROM builder AS runtime
SHELL [ "/bin/bash", "-eo", "pipefail", "-c" ]

WORKDIR /metacpan-grep-front-end

# Build arguments
ARG APP_ENV=development
ARG PLACKUP_ARGS="--port 3000"

# Runtime
ENV APP_ENV=$APP_ENV
ENV PLACKUP_ARGS=$PLACKUP_ARGS

COPY --from=zoekt /out/ /usr/local/bin/

# .dockerignore is used to exclude files from the build context
COPY src/ ./

# always expose a consistent port
EXPOSE 3000
# volume controlled by the docker-compose.yml
VOLUME [ "/metacpan-cpan-extracted" ]

# Make the entrypoint script executable
RUN chmod +x docker-entrypoint.sh

# Use the dynamic entrypoint
ENTRYPOINT ["./docker-entrypoint.sh"]
CMD ["serve"]
