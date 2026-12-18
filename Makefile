NAME := Shelf
VERSION := 1.0.0
APP := dist/$(NAME).app
EXECUTABLE := dist/$(NAME).app/Contents/MacOS/$(NAME)

.PHONY: install run test lint release clean

build:
	mkdir -p dist/$(NAME).app/Contents/{MacOS,Resources}
	swiftc -parse-as-library Sources/main.swift -o $(EXECUTABLE)
	cp Info.plist dist/$(NAME).app/Contents/Info.plist

install: build
	mkdir -p "$(HOME)/Applications"
	rm -rf "$(HOME)/Applications/$(NAME).app"
	cp -R "$(APP)" "$(HOME)/Applications/"

run: build
	open "$(APP)"

test: build
	./$(EXECUTABLE) --selftest

lint:
	swiftc -parse-as-library -warnings-as-errors Sources/main.swift -o /tmp/shelf-lint
	rm -f /tmp/shelf-lint

release: build
	mkdir -p dist
	codesign --force --sign - "$(APP)"
	cd dist && zip -qry "$(NAME)-$(VERSION).zip" "$(NAME).app"
	shasum -a 256 "dist/$(NAME)-$(VERSION).zip"

clean:
	rm -rf dist
