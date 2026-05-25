.PHONY: build test app run install clean

build:
	swift build

test:
	swift run KeyboardAutoSwitchTests

app:
	./scripts/build-app.sh

run: app
	open ./KeyboardAutoSwitch.app

install: app
	rm -rf /Applications/KeyboardAutoSwitch.app
	cp -R ./KeyboardAutoSwitch.app /Applications/KeyboardAutoSwitch.app
	@echo "Installed to /Applications. Launch it, then grant Input Monitoring."

clean:
	swift package clean
	rm -rf ./KeyboardAutoSwitch.app
