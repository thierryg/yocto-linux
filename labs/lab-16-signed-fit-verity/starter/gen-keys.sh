#!/bin/sh
# Lab 16: create a development key pair to sign the FIT image.
# usage: gen-keys.sh <directory> [key name]
# These keys protect nothing: never use them in a product, never commit them.
set -eu

dir=${1:?usage: gen-keys.sh <directory> [key name]}
name=${2:-lab16-dev}

umask 077
mkdir -p "$dir"
if [ -e "$dir/$name.key" ]; then
    echo "$dir/$name.key already exists, nothing to do"
    exit 0
fi
openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:2048 -out "$dir/$name.key"
openssl req -batch -new -x509 -days 365 -subj "/CN=Lab 16 development key" \
    -key "$dir/$name.key" -out "$dir/$name.crt"
echo "Created $dir/$name.key and $dir/$name.crt"
