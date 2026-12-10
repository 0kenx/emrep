build:
    zig build --release=fast

test:
    zig build test

fmt: build
    zig fmt build.zig build.zig.zon src
    ./zig-out/bin/emrep

fmt-check: build
    zig fmt --check build.zig build.zig.zon src
    ./zig-out/bin/emrep --check

emrep: build
    ./zig-out/bin/emrep --dashes-only

emrep-check: build
    ./zig-out/bin/emrep --dashes-only --check

comment-clean: build
    ./zig-out/bin/emrep --comments-only

comment-clean-check: build
    ./zig-out/bin/emrep --comments-only --check
