.PHONY: run test

# ローカルのコードを優先して起動する（開発用）
run:
	nvim --cmd "set rtp^=$(CURDIR)"

# 依存なしのテストランナー
test:
	nvim --headless --clean -l tests/run.lua
