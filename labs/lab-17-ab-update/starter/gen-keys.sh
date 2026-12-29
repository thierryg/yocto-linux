#!/bin/sh
# Lab 17: create a development CA and a certificate to sign RAUC bundles.
# usage: gen-keys.sh <directory>
# These keys protect nothing: never use them in a product, never commit them.
set -eu

dir=${1:?usage: gen-keys.sh <directory>}

umask 077
mkdir -p "$dir"
if [ -e "$dir/ca.key.pem" ]; then
    echo "$dir/ca.key.pem already exists, nothing to do"
    exit 0
fi

cat > "$dir/ext.cnf" <<EOF
[ca]
basicConstraints = critical, CA:TRUE
keyUsage = critical, keyCertSign, cRLSign
subjectKeyIdentifier = hash
[signing]
basicConstraints = critical, CA:FALSE
keyUsage = critical, digitalSignature
subjectKeyIdentifier = hash
authorityKeyIdentifier = keyid
EOF

new_key() { openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:3072 -out "$1"; }

# The CA certificate goes into the image. The CA key would stay offline.
new_key "$dir/ca.key.pem"
openssl req -batch -new -subj "/O=Training/CN=Lab 17 development CA" -key "$dir/ca.key.pem" |
    openssl x509 -req -days 3650 -signkey "$dir/ca.key.pem" \
        -extfile "$dir/ext.cnf" -extensions ca -out "$dir/ca.cert.pem"

# The signing key is the one that the build uses.
new_key "$dir/signing.key.pem"
openssl req -batch -new -subj "/O=Training/CN=Lab 17 bundle signing" -key "$dir/signing.key.pem" |
    openssl x509 -req -days 365 -CA "$dir/ca.cert.pem" -CAkey "$dir/ca.key.pem" -set_serial 1 \
        -extfile "$dir/ext.cnf" -extensions signing -out "$dir/signing.cert.pem"
echo "Created the CA and the signing certificate in $dir"
