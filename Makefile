.PHONY: all build verify audit clean
all build verify:
	python3 tools/build.py
audit:
	python3 tools/verify_repository.py
clean:
	rm -rf build
