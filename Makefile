
.PHONY: all up-dev up-prod up up-zoekt test test-setup t design-system

APP_ENV ?= development
DOCKER_ENV := $(if $(filter $(APP_ENV),test-setup),test,$(APP_ENV))

# Add overload config for docker-compose
ifeq ($(APP_ENV),development)
  COMPOSE_FILE=docker-compose.yml:docker-compose.dev.yml
else ifeq ($(APP_ENV),test-setup)
  COMPOSE_FILE=docker-compose.yml:docker-compose.dev.yml:docker-compose.test-setup.yml
else ifeq ($(APP_ENV),test)
  COMPOSE_FILE=docker-compose.yml:docker-compose.dev.yml:docker-compose.test.yml
else
  COMPOSE_FILE=docker-compose.yml
endif

# The small CPAN extract the development site searches, cloned next to this repository.
CPAN_LITE ?= ../metacpan-cpan-extracted-lite
CPAN_LITE_URL := https://github.com/metacpan/metacpan-cpan-extracted-lite.git

all: cpan-lite
	$(MAKE) up

up-dev test test-setup: cpan-lite

.PHONY: cpan-lite
cpan-lite:
	@test -d $(CPAN_LITE)/.git || git clone --depth 1 $(CPAN_LITE_URL) $(CPAN_LITE)

up:
	ln -sf config/docker-compose.$(DOCKER_ENV).env .env
	APP_ENV=$(DOCKER_ENV) docker compose -f $(subst :, -f ,$(COMPOSE_FILE)) up --build --exit-code-from grep

up-dev:
	$(MAKE) up APP_ENV=development

# the development site with a zoekt index listing the matching files
up-zoekt: cpan-lite
	$(MAKE) up COMPOSE_FILE=docker-compose.yml:docker-compose.dev.yml:docker-compose.zoekt.yml

up-prod:
	$(MAKE) up APP_ENV=production

t: test

test-setup:
	$(MAKE) up APP_ENV=test-setup

test:
	$(MAKE) up APP_ENV=test

bash:
	docker exec -it grep-container /bin/bash

# Copies the runtime files of design-system/ into src/public/ (served at /design-system/).
# tools/check-design-system.pl fails when the copies drift.
DESIGN_SYSTEM_FILES := tokens.css components.css theme.js
design-system:
	mkdir -p src/public/design-system
	cp $(addprefix design-system/,$(DESIGN_SYSTEM_FILES)) src/public/design-system/
