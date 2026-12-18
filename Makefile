SCRIPTS_DIRECTORY ?= $(abspath $(CURDIR)/../scripts)
# Toolchain locations are machine-specific, so they are resolved per machine by the
# versioned resolver in the shared scripts dir (scripts/bot-helpers/portable.mk).
# Do NOT include portable.mk here: bot_army_infra/make/common.mk includes it at the
# bottom of this file, and a second include warns "overriding commands for target
# `mix-location'" on every invocation.

.PHONY: setup help deps test test-integration test-full credo dialyzer coverage check format clean release publish-release push-and-publish logs _compile-impl


##@ Setup commands
setup: deps setup-hooks ## Set up project (deps.get + install git hooks)
	@echo "Setup complete. Run 'make python-setup' to install MLX Whisper."

deps:
	$(MIX) deps.get

##@ Development commands
test: ## Run all tests (excludes integration)
	$(MIX) test

test-integration: ## Run integration tests (requires Python/MLX)
	$(MIX) test --include integration --trace

test-full: ## Run all tests including integration
	$(MIX) test --include integration --include nats_live --trace

credo: ## Run linter
	$(MIX) credo --min-priority high

# Called by the shared `compile` target (bot_army_infra/make/common.mk), which
# `make push` depends on. Without it `make push` dies with
# "No rule to make target '_compile-impl'".
_compile-impl:
	@LOG_FILE="/tmp/compile-full-$$(date +%s).log"; \
	echo "Compiling and logging to $$LOG_FILE..."; \
	set -o pipefail; \
	$(MIX) compile 2>&1 | tee "$$LOG_FILE"; \
	rc=$$?; \
	echo "✓ Compilation log: $$LOG_FILE"; \
	exit $$rc

dialyzer: deps ## Run static analysis
	$(MIX) dialyzer

coverage: ## Run tests with coverage
	$(MIX) coveralls

check: test credo dialyzer ## Run all checks (test, credo, dialyzer)
	@echo "All checks passed!"

format: ## Format Elixir code
	$(MIX) format

clean: ## Clean build artifacts
	$(MIX) clean
	rm -rf _build cover

##@ Python commands
python-setup: ## Install Python dependencies for whisper_server.py
	pip3 install -r priv/python/requirements.txt

python-test: ## Test whisper_server.py standalone
	@echo '{"command": "ping"}' | python3 priv/python/whisper_server.py

##@ Release commands
release: check ## Build OTP release locally
	@echo "==============================================="
	@echo "Building OTP release"
	@echo "==============================================="
	rm -rf _build/prod/rel/voice_capture_bot
	MIX_ENV=prod $(MIX) release
	@echo ""
	@echo "Release built successfully"
	@echo "Location: _build/prod/rel/voice_capture_bot/"
	@echo ""

publish-release: release ## Build, package, and publish to GitHub
	@echo "==============================================="
	@echo "Publishing release to GitHub"
	@echo "==============================================="
	@echo ""
	@set -e; \
	VERSION=$$(sed -n 's/^[[:space:]]*version:[[:space:]]*"\([^"]*\)".*/\1/p' mix.exs | head -n 1); \
	if [ -z "$$VERSION" ]; then \
		echo "Failed to resolve version from mix.exs"; \
		exit 1; \
	fi; \
	TARBALL="voice_capture_bot-$$VERSION.tar.gz"; \
	echo "Version: $$VERSION"; \
	echo "Creating release tarball..."; \
	tar -czf "$$TARBALL" -C _build/prod/rel voice_capture_bot/; \
	echo "Tarball created: $$TARBALL"; \
	echo ""; \
	echo "Creating GitHub release v$$VERSION..."; \
	if gh release view "v$$VERSION" >/dev/null 2>&1; then \
		gh release upload "v$$VERSION" "$$TARBALL" --clobber; \
	else \
		gh release create "v$$VERSION" "$$TARBALL" \
			--title "Release v$$VERSION" \
			--notes "Voice Capture Bot Elixir release v$$VERSION. Local Whisper STT for Bot Army." \
			--draft=false; \
	fi; \
	echo "Release published to GitHub"

	@$(MAKE) publish-deploy-event TARGET=air
##@ Normal workflow
push-and-publish: ## Push then publish release asset
	@git push && $(MAKE) publish-release

##@ Operations (deployed server logs)
logs: ## Tail server log with grc
	@$(SCRIPTS_DIRECTORY)/tail_bot_log.sh


# ── Shared targets (push, git-push, credo, setup-hooks, compile, pre-push-cleanup,
# bump-version, sync-hook). Defined once in bot_army_infra so they cannot drift
# per repo.
# * bot_army_voice_capture had NO push / git-jush / bump-version target: the standard fleet
# driver (bump → push → publish → deploy) could not drive it at all.
#
# No version bump: build tooling only; the release artifact is unchanged.
COMMON_MK_SKIP := credo
BOT_ARMY_COMMON_MK := $(abspath $(CURDIR)/../bot_army_infra/make/common.mk)
ifeq ($(wildcard $(BOT_ARMY_COMMON_MK)),)
$(warning bot_army_infra not found at $(BOT_ARMY_COMMON_MK) - shared targets unavailable)
else
include $(BOT_ARMY_COMMON_MK)
endif
HELP_TITLE := Voice Capture Bot
