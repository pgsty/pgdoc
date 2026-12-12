# PostgreSQL 18 双语文档站（Oink / Hugo Extended）
#
# 常用目标：
#   make theme     获取/恢复 vendored 主题（github.com/pgsty/oink，固定 commit）
#   make gen       生成 6 张构建期 SGML 表（errcodes/keywords/wait-event/features/...）
#   make content   生成 Markdown 内容（en + zh 双语，依赖 gen）
#   make build     构建静态站点到 public/
#   make serve     本地预览（默认 14771 端口）
#   make check     残留标记/内部链接/双语对齐自动化检查
#   make all       补齐缺页、检查、构建

OINK_REPO   ?= https://github.com/pgsty/oink
OINK_TAG    := v1.9.1
OINK_COMMIT := be44c35b5565c1638565293818a3e93869c4c856
HUGO        ?= hugo
PYTHON      ?= python3
PORT        ?= 14771

.PHONY: theme gen content prepare build serve check clean all

all: check build

theme:
	@set -eu; \
	if test "$$(cat themes/oink/.oink-commit 2>/dev/null)" = "$(OINK_COMMIT)"; then exit 0; fi; \
	mkdir -p themes .hugo_cache; \
	work=$$(mktemp -d "$$(pwd)/.hugo_cache/oink.XXXXXX"); \
	trap 'rm -rf "$$work"' EXIT; \
	git init -q --bare "$$work/repo"; \
	git -C "$$work/repo" fetch -q --depth=1 "$(OINK_REPO)" "refs/tags/$(OINK_TAG)"; \
	test "$$(git -C "$$work/repo" rev-parse 'FETCH_HEAD^{commit}')" = "$(OINK_COMMIT)"; \
	git -C "$$work/repo" archive -o "$$work/theme.tar" "$(OINK_COMMIT)" \
	  assets data i18n layouts schema static go.mod hugo.yaml theme.toml LICENSE NOTICE VENDOR.json README.md; \
	mkdir "$$work/oink"; tar -xf "$$work/theme.tar" -C "$$work/oink"; \
	echo "$(OINK_COMMIT)" > "$$work/oink/.oink-commit"; \
	if test -e themes/oink; then \
	  previous=$$(mktemp -d .hugo_cache/previous-oink.XXXXXX); \
	  mv themes/oink "$$previous/oink"; echo "Previous theme saved in $$previous/oink"; \
	fi; \
	mv "$$work/oink" themes/oink

gen: theme
	@bash tools/generate_tables.sh

content: gen
	$(PYTHON) tools/convert.py

prepare: gen
	$(PYTHON) tools/convert.py --missing-only

build: prepare
	$(HUGO) --gc --minify --printPathWarnings

serve: prepare
	$(HUGO) server --bind 127.0.0.1 --port $(PORT)

check: prepare
	$(PYTHON) -m unittest discover -s tools -p 'test_*.py'
	$(PYTHON) tools/check_content.py

clean:
	rm -rf public resources .hugo_build.lock .hugo_cache
