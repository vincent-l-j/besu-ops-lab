.PHONY: ci test

ci: test

test:
	@bash tests/run.sh
