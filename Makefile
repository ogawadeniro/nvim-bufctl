# Makefile のあるディレクトリ（別ディレクトリからの実行にも対応）
ROOT := $(dir $(abspath $(lastword $(MAKEFILE_LIST))))

# テストスイートを実行する
.PHONY: test
test:
	cd "$(ROOT)" && bash scripts/test.sh
