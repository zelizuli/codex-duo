APP := .build/Codex 2.app
EXE := $(APP)/Contents/MacOS/CodexDuo
DEST := $(HOME)/Applications/Codex 2.app

.PHONY: app test install check

app: .build/Duo.icns
	swift build -c release
	mkdir -p "$(APP)/Contents/MacOS" "$(APP)/Contents/Resources"
	install -m 755 "$$(swift build -c release --show-bin-path)/CodexDuo" "$(EXE)"
	install -m 644 Bundle/Info.plist "$(APP)/Contents/Info.plist"
	install -m 644 .build/Duo.icns "$(APP)/Contents/Resources/Duo.icns"
	codesign --force --sign - --options runtime "$(APP)"
	codesign --verify --strict "$(APP)"

.build/Duo.icns: Tools/Icon.swift
	mkdir -p .build
	swift Tools/Icon.swift "$@"

test:
	swift test

check: app
	plutil -lint "$(APP)/Contents/Info.plist"
	find "$(APP)" -type f -print
	otool -L "$(EXE)"
	@nm -u "$(EXE)" | swift demangle > .build/imports.txt
	@if grep -Ei 'NSTask|NSClassFromString.*WebView|WKWebView|JavaScriptCore|Foundation\.Process\.|_posix_spawn|_execve|_popen|_system$$' .build/imports.txt; then exit 1; fi
	@test "$$(find "$(APP)" -type f | wc -l)" -eq 4

install: app
	@if test -e "$(DEST)" || test -L "$(DEST)"; then echo "Move the previous copy of $(DEST) aside first."; exit 1; fi
	mkdir -p "$(HOME)/Applications"
	ditto "$(APP)" "$(DEST)"
	codesign --verify --strict "$(DEST)"
