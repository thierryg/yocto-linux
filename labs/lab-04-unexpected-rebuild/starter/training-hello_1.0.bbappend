# Lab 4 starter: compiles the CI build ID into the program.
TRAINING_BUILD_ID ?= "local"

do_compile:prepend() {
    sed -i '/build_id/d' ${S}/hello.c
    echo 'const char build_id[] __attribute__((used)) = "build-id=${TRAINING_BUILD_ID}";' >> ${S}/hello.c
}
