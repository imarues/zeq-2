NAME := KiraStore
PLATFORM := iphoneos
SCHEMES := Ksign
APP_NAME := KiraStore
IPA_NAME := KiraStore
TMP := $(TMPDIR)/$(NAME)
STAGE := $(TMP)/stage
APP := $(TMP)/Build/Products/Release-$(PLATFORM)

.PHONY: all clean $(SCHEMES)

all: $(SCHEMES)

clean:
	rm -rf "$(TMP)"
	rm -rf packages
	rm -rf Payload

deps:
	rm -rf deps || true
	mkdir -p deps
	curl -L -o deps/server.crt https://backloop.dev/backloop.dev-cert.crt || true
	curl -L -o deps/server.key1 https://backloop.dev/backloop.dev-key.part1.pem || true
	curl -L -o deps/server.key2 https://backloop.dev/backloop.dev-key.part2.pem || true
	cat deps/server.key1 deps/server.key2 > deps/server.pem 2>/dev/null || true
	rm -f deps/server.key1 deps/server.key2
	echo "*.backloop.dev" > deps/commonName.txt

widget:
	gem list -i xcodeproj > /dev/null 2>&1 || gem install xcodeproj --no-document
	ruby scripts/add_widget_extension.rb

$(SCHEMES): deps widget
	xcodebuild \
	    -project Ksign.xcodeproj \
	    -scheme "$@" \
	    -configuration Release \
	    -arch arm64 \
	    -sdk $(PLATFORM) \
	    -derivedDataPath $(TMP) \
	    -skipPackagePluginValidation \
	    CODE_SIGNING_ALLOWED=NO \
	    ALWAYS_EMBED_SWIFT_STANDARD_LIBRARIES=NO

	rm -rf Payload
	rm -rf "$(STAGE)/"
	mkdir -p "$(STAGE)/Payload"

	mv "$(APP)/$(APP_NAME).app" "$(STAGE)/Payload/$(APP_NAME).app"

	cp deps/* "$(STAGE)/Payload/$(APP_NAME).app/" || true

	# KiraStore JSON is now local only. No GitHub/raw download here.
	# Put your full store file at: Ksign/Resources/kirastore-index.json
	# Optional fallback: put kirastore-index.json in the repository root.
	if [ -s "Ksign/Resources/kirastore-index.json" ]; then \
		cp "Ksign/Resources/kirastore-index.json" "$(STAGE)/Payload/$(APP_NAME).app/kirastore-index.json"; \
	elif [ -s "kirastore-index.json" ]; then \
		cp "kirastore-index.json" "$(STAGE)/Payload/$(APP_NAME).app/kirastore-index.json"; \
	else \
		echo "ERROR: kirastore-index.json not found."; \
		echo "Upload it to Ksign/Resources/kirastore-index.json before running make."; \
		exit 1; \
	fi

	# Verify bundled KiraStore JSON exists and is valid before packaging.
	test -s "$(STAGE)/Payload/$(APP_NAME).app/kirastore-index.json"
	python3 -m json.tool "$(STAGE)/Payload/$(APP_NAME).app/kirastore-index.json" > /tmp/kirastore-index.check.json

	mkdir -p "$(STAGE)/Payload/$(APP_NAME).app/signing-assets/iKiraPlus"

	cp Ksign/signing-assets/iKiraPlus/cert.p12 "$(STAGE)/Payload/$(APP_NAME).app/signing-assets/iKiraPlus/"
	cp Ksign/signing-assets/iKiraPlus/cert.mobileprovision "$(STAGE)/Payload/$(APP_NAME).app/signing-assets/iKiraPlus/"
	cp Ksign/signing-assets/iKiraPlus/cert.txt "$(STAGE)/Payload/$(APP_NAME).app/signing-assets/iKiraPlus/"

	chmod -R 0755 "$(STAGE)/Payload/$(APP_NAME).app"
	rm -rf "$(STAGE)/Payload/$(APP_NAME).app/_CodeSignature"
	codesign --force --deep --sign - --timestamp=none "$(STAGE)/Payload/$(APP_NAME).app"

	ln -sf "$(STAGE)/Payload" Payload

	mkdir -p packages
	zip -r9 "packages/$(IPA_NAME).ipa" Payload
