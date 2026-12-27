.PHONY: help build run quit preview verify test perf memory film shots eval-agent eval-compare docs-images settings-fit logos demo samples dev-state dev-sign dev-revoke account examples admin spots spots-install store-test store-sign store-publish store-status release release-build

TEST_LIMITS := -test-timeouts-enabled YES -default-test-execution-time-allowance 120 -maximum-test-execution-time-allowance 300
GENERATE := cd app && xcodegen generate >/dev/null
XCODE := cd app && DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild -project Openspot.xcodeproj -scheme Openspot -destination 'platform=macOS'
NIGHTLY := .temp/dd/Build/Products/Debug/Openspot Nightly.app
PREVIEW := .temp/preview/Build/Products/Preview/Openspot Nightly.app
SERVERS = $(if $(filter-out production local,$(TO)),$(error TO takes production or local),$(TO))
SPOTS = $(wildcard $(if $(S),$(addsuffix /$(S).spot,store examples admin),store/*.spot))

help:
	@echo "make build [TO=production|local]    builds the Debug app, Openspot Nightly"
	@echo "make run [TO=production|local]      builds the Debug app and opens it"
	@echo "make preview [TO=production|local]  builds the Debug app as optimized as a release, and opens it; TO is production unless given"
	@echo "make quit                           quits the Debug or Preview app"
	@echo "make verify                         runs every check and test"
	@echo "make test T=<class>                 runs one test class"
	@echo "make perf | memory | film | shots   measure and picture motions, memory and the menu"
	@echo "make logos                          draws the logos of services from their art, and a sheet of them all"
	@echo "make settings-fit | docs-images     check Settings at its smallest width, take the images of the docs"
	@echo "make eval-agent | eval-compare      grade an agent on the tasks of scripts/agent-eval"
	@echo "make dev-state                      quits the Debug app and resets its state, so its next run opens the Welcome"
	@echo "make dev-sign | dev-revoke          keeps or removes the permissions of a Debug build"
	@echo "make account [AS=alice|bob|carol|none]  signs the Debug build in as a test account, or out"
	@echo "make examples | samples             adds the example spots, writes the samples of the store spots"
	@echo "make admin                          adds the spots of a Store admin, such as Releases"
	@echo "make spots                          lists the spots of store, examples and admin by their ids"
	@echo "make spots-install [S=<id>]         adds one of them to the Debug build, or every store spot"
	@echo "make demo D=attachment|toast|signing  sets up a demo"
	@echo "make store-test [S=<id>]            runs the tests of a store spot, or of each one"
	@echo "make store-status [S=<ids>]         lists each store spot, and whether it is to sign, to publish, waiting or approved in production"
	@echo "make store-sign TO=production|local [S=<ids>]  signs each store spot, or those of a list, in place as the installed app's account, or into .temp/store-sign as the Debug build's"
	@echo "make store-publish TO=production|local [S=<ids>]  publishes each store spot, or those of a list"
	@echo "make release V=1.2.3 | release-build V=1.2.3  publishes a release, or only builds its DMG"

build:
	$(GENERATE)
	mkdir -p .temp
	$(XCODE) -derivedDataPath ../.temp/dd OPENSPOT_SERVERS=$(SERVERS) build >../.temp/build.log 2>&1 || { grep error: ../.temp/build.log; exit 1; }

run: quit build
	open "$(NIGHTLY)"

quit:
	@for app in "$(NIGHTLY)" "$(PREVIEW)"; do \
	  tries=0; \
	  while [ -x "$$app/Contents/Helpers/openspot" ] && [ $$tries -lt 50 ] && "$$app/Contents/Helpers/openspot" app quit >/dev/null 2>&1; do tries=$$((tries + 1)); sleep 0.2; done; \
	done

preview: quit
	$(GENERATE)
	mkdir -p .temp
	$(XCODE) -configuration Preview -derivedDataPath ../.temp/preview OPENSPOT_SERVERS=$(or $(SERVERS),production) CURRENT_PROJECT_VERSION=$$(git rev-list --count HEAD) build >../.temp/preview.log 2>&1 || { grep error: ../.temp/preview.log; exit 1; }
	open "$(PREVIEW)"

verify:
	sh scripts/check-core.sh
	sh scripts/check-tests.sh
	sh scripts/check-comments.sh
	sh scripts/check-motion.sh
	sh scripts/check-names.sh
	sh scripts/check-files.sh
	sh scripts/check-getters.sh
	sh scripts/check-spots.sh
	sh scripts/check-processes.sh
	sh scripts/check-opens.sh
	sh scripts/check-glass.sh
	sh scripts/check-shapes.sh
	sh scripts/check-windows.sh
	sh scripts/check-tokens.sh
	sh scripts/check-tools.sh
	sh scripts/check-presses.sh
	sh scripts/spot-tests.sh
	$(GENERATE)
	flags=$$(sh scripts/store-tests.sh skip) && ($(XCODE) -derivedDataPath ../.temp/dd $(TEST_LIMITS) $$flags test) || { sh scripts/test-faults.sh; exit 1; }

test:
	$(GENERATE)
	($(XCODE) -derivedDataPath ../.temp/dd $(TEST_LIMITS) -only-testing:OpenspotTests/$(T) test) || { sh scripts/test-faults.sh; exit 1; }

store-test: IDS = $(or $(S),$(patsubst store/%.spot,%,$(wildcard store/*.spot)))
store-test:
	@sh scripts/store-tests.sh only $(IDS) >/dev/null
	sh scripts/spot-tests.sh . $(patsubst %,store/%.spot,$(IDS))
	$(GENERATE)
	flags=$$(sh scripts/store-tests.sh only $(IDS)) && $(XCODE) -derivedDataPath ../.temp/dd $(TEST_LIMITS) $$flags test

perf:
	sh scripts/motion-perf.sh $(N)

memory:
	sh scripts/memory-budget.sh $(N)

film:
	sh scripts/motion-film.sh

shots:
	sh scripts/menu-shots.sh

eval-agent:
	MODEL=$(or $(MODEL),sonnet) sh scripts/agent-eval.sh $(or $(LABEL),base) $(or $(N),3) $(TASKS)

eval-compare:
	python3 -I scripts/agent-eval/summary.py $(foreach l,$(LABELS),.temp/agent-eval/$(l)/runs.tsv)

logos:
	sh scripts/logos.sh
	$(MAKE) build
	sh scripts/logos-sheet.sh

settings-fit: build
	sh scripts/settings-fit.sh

docs-images: build
	sh scripts/docs-images.sh

demo:
	$(if $(filter attachment toast signing,$(D)),,$(error D takes attachment, toast or signing))
	sh scripts/$(D)-demo.sh

samples:
	sh scripts/samples.sh

dev-state:
	$(MAKE) quit
	rm -rf .temp/openspot
	mkdir -p .temp/openspot/spots

dev-sign:
	security find-identity -v -p codesigning | awk -F'"' '/Apple Development/ { print "CODE_SIGN_IDENTITY = " $$2; exit }' > app/Local.xcconfig
	grep -q . app/Local.xcconfig || { rm app/Local.xcconfig; echo "No Apple Development certificate in the Keychain." >&2; exit 1; }

dev-revoke:
	tccutil reset All openspot.celis.ai.dev

account:
	sh scripts/account.sh $(if $(filter default,$(origin AS)),,$(AS))

examples:
	sh scripts/spot-build.sh examples/*.spot
	mkdir -p .temp/openspot/spots
	cp -R examples/. .temp/openspot/spots/

admin:
	mkdir -p .temp/openspot/spots
	cp -R admin/. .temp/openspot/spots/

spots:
	@sh scripts/spot-list.sh

spots-install:
	$(if $(SPOTS),,$(error No spot $(S) in store, examples or admin. make spots lists them))
	-@for spot in $(SPOTS); do [ ! -f $$spot/tests/pictures.sh ] || sh $$spot/tests/pictures.sh; done
	sh scripts/spot-build.sh $(SPOTS)
	mkdir -p .temp/openspot/spots
	rm -rf $(addprefix .temp/openspot/spots/,$(notdir $(SPOTS)))
	cp -R $(SPOTS) .temp/openspot/spots/

store-sign:
	$(if $(SERVERS),,$(error Give the account: make store-sign TO=production or TO=local))
	$(if $(filter local,$(SERVERS)),$(MAKE) quit build TO=local)
	sh scripts/sign-store.sh $(if $(filter local,$(SERVERS)),"$(CURDIR)/$(NIGHTLY)/Contents/Helpers/openspot" "$(CURDIR)/.temp/store-sign",/Applications/Openspot.app/Contents/Helpers/openspot "") $(S)

store-publish:
	$(if $(SERVERS),,$(error Give the store: make store-publish TO=production or TO=local))
	$(if $(filter local,$(SERVERS)),$(MAKE) quit build TO=local)
	$(if $(filter production,$(SERVERS)),OPENSPOT_CLI=/Applications/Openspot.app/Contents/Helpers/openspot) sh scripts/publish-store.sh store "$(if $(filter production,$(SERVERS)),signed)" $(S)

store-status:
	@sh scripts/store-status.sh /Applications/Openspot.app/Contents/Helpers/openspot store $(S)

release:
	sh scripts/release.sh publish "$(V)"

release-build:
	sh scripts/release.sh build "$(V)"
