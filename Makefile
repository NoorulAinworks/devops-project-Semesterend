SRC_DIR := src
OUT_DIR := out
SOURCES := $(wildcard $(SRC_DIR)/*.md)
OUTPUTS := $(patsubst $(SRC_DIR)/%.md,$(OUT_DIR)/%.html,$(SOURCES))

.PHONY: all check build test lint package serve clean ci deps

all: build

check: ## fail if there are no sources
	@n=$$(ls $(SRC_DIR)/*.md 2>/dev/null | wc -l); \
	if [ "$$n" -eq 0 ]; then echo "check: no .md sources"; exit 1; fi; \
	echo "check: found $$n source file(s) in $(SRC_DIR)"

node_modules: package-lock.json
	npm ci
	@touch node_modules

deps: node_modules ## install exactly what the lock file says

$(OUT_DIR):
	mkdir -p $(OUT_DIR)

$(OUT_DIR)/%.html: $(SRC_DIR)/%.md package-lock.json | $(OUT_DIR) node_modules
	@echo "  BUILD $< -> $@"
	@npm run --silent build -- $< $@

build: $(OUTPUTS) ## render every page

test: build ## run the test suite against what was built
	@npm test --silent
coverage: build ## the tests again, writing coverage/lcov.info for SonarQube
	@mkdir -p coverage
	node --test --experimental-test-coverage \
		--test-reporter=spec --test-reporter-destination=stdout \
		--test-reporter=lcov --test-reporter-destination=coverage/lcov.info
lint: node_modules ## static analysis: seconds, so it runs first
	npm run --silent lint
package: test ## produce the versioned artifact
	npm pack
serve: build  ## run the site as a service (settings from the environment)
	node tools/server.js
clean: ## remove all generated files
	rm -rf $(OUT_DIR) coverage *.tgz

ci: clean deps check lint test package ## the build server entry point
