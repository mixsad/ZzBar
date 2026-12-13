SHELL := /bin/bash

.PHONY: help build test app pair run dev icons lint format clean

help:
	@echo "ZzBar"
	@echo "  make build    编译（debug）"
	@echo "  make test     单元测试"
	@echo "  make app      打包 dist/ZzBar.app（release）"
	@echo "  make pair     打包 Apple Silicon / Intel 两个 zip（项目根目录）"
	@echo "  make run      打包并启动"
	@echo "  make dev      结束旧进程 -> 重新打包 -> 启动"
	@echo "  make icons    导出菜单栏图标预览到 docs/assets"
	@echo "  make lint     swift-format 检查"
	@echo "  make format   swift-format 自动格式化"
	@echo "  make clean    清理构建产物"

build:
	swift build

test:
	swift test

app:
	bash scripts/build_app.sh

pair:
	bash scripts/build_pair.sh

run: app
	open dist/ZzBar.app

dev:
	bash scripts/dev_run.sh

icons: build
	@# 单张预览固定导出到 .build/icon-preview，避免把 20 多张散图塞进 docs/assets。
	./.build/debug/ZzBar --export-icons .build/icon-preview
	@echo "预览已导出到 .build/icon-preview（docs/assets 里的合集图请按需合拼）"

lint:
	swift format lint -r Sources Tests

format:
	swift format -i -r Sources Tests

clean:
	rm -rf .build dist
