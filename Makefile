SCHEME := PlayPaperMagic
PROJECT := PlayPaperMagic.xcodeproj
BUNDLE := app.playpapermagic
SIMULATOR := iPad (A16)
DERIVED := build/DerivedData
APP := $(DERIVED)/Build/Products/Debug-iphonesimulator/$(SCHEME).app
UDID := $(shell xcrun simctl list devices available | sed -n 's/.*$(SIMULATOR) (\([A-F0-9-]*\)).*/\1/p' | head -1)

DEVICE_DERIVED := build/DerivedDataDevice
DEVICE_APP := $(DEVICE_DERIVED)/Build/Products/Release-iphoneos/$(SCHEME).app
IPA := build/PlayPaperMagic.ipa

.PHONY: start stop rebuild build boot install launch ipa

start:
	@echo "==> Compilando"
	@$(MAKE) build
	@echo "==> Ligando o simulador $(SIMULATOR)"
	@$(MAKE) boot
	@echo "==> Instalando e abrindo"
	@$(MAKE) install
	@$(MAKE) launch
	@echo "App aberto."

stop:
	@xcrun simctl terminate $(UDID) $(BUNDLE) >/dev/null 2>&1 || true
	@xcrun simctl shutdown $(UDID) >/dev/null 2>&1 || true
	@echo "App e simulador parados."

rebuild:
	xcodebuild \
		-project $(PROJECT) \
		-scheme $(SCHEME) \
		-destination 'generic/platform=iOS Simulator' \
		-configuration Debug \
		-derivedDataPath $(DERIVED) \
		CODE_SIGNING_ALLOWED=NO \
		clean build
	$(MAKE) start

build:
	xcodebuild \
		-project $(PROJECT) \
		-scheme $(SCHEME) \
		-destination 'generic/platform=iOS Simulator' \
		-configuration Debug \
		-derivedDataPath $(DERIVED) \
		CODE_SIGNING_ALLOWED=NO \
		build

boot:
	@test -n "$(UDID)" || (echo "Simulador '$(SIMULATOR)' não encontrado." && exit 1)
	@xcrun simctl boot $(UDID) >/dev/null 2>&1 || true
	@echo "Esperando o simulador ficar pronto..."
	@xcrun simctl bootstatus $(UDID) -b
	@open -a Simulator --args -CurrentDeviceUDID $(UDID)

install: boot
	xcrun simctl install $(UDID) "$(APP)"

launch: boot
	xcrun simctl terminate $(UDID) $(BUNDLE) >/dev/null 2>&1 || true
	xcrun simctl launch $(UDID) $(BUNDLE)

ipa:
	@echo "==> Compilando para iPhone e iPad"
	xcodebuild \
		-project $(PROJECT) \
		-scheme $(SCHEME) \
		-sdk iphoneos \
		-configuration Release \
		-destination 'generic/platform=iOS' \
		-derivedDataPath $(DEVICE_DERIVED) \
		CODE_SIGNING_ALLOWED=NO \
		CODE_SIGNING_REQUIRED=NO \
		CODE_SIGN_IDENTITY="" \
		build
	@echo "==> Empacotando $(IPA)"
	rm -rf build/Payload
	mkdir -p build/Payload
	ditto "$(DEVICE_APP)" "build/Payload/$(SCHEME).app"
	codesign --force --sign - --timestamp=none "build/Payload/$(SCHEME).app"
	rm -f "$(IPA)"
	cd build && zip -qry PlayPaperMagic.ipa Payload
	rm -rf build/Payload
	@echo "Instalador pronto: $(IPA)"
