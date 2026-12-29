#!/bin/bash
# One script for every CI system. The YAML files only choose a stage and a role.
# Usage: ci/run.sh parse|build|test|publish
#
# CI_ROLE   writer or reader: which cache configuration to use (default: reader)
# CI_TOP    directory for the setup (default: ./ci-work)
# BITBAKE   directory of a bitbake clone, for bitbake-setup (default: ./bitbake)
set -eu

stage=${1:?usage: ci/run.sh parse|build|test|publish}
ci=$(cd "$(dirname "$0")" && pwd)
top=${CI_TOP:-$PWD/ci-work}
role=${CI_ROLE:-reader}
bitbake=${BITBAKE:-$PWD/bitbake}
image=training-image

mkdir -p "$top/builds"
# bitbake-setup links conf/site.conf of the build directory to this file.
cp "$ci/$role.conf" "$top/builds/site.conf"

if [ ! -d "$top/builds/training" ]; then
    "$bitbake/bin/bitbake-setup" \
        --global-settings "$top/settings.conf" \
        --setting default top-dir-prefix "$top" \
        --setting default top-dir-name builds \
        init --non-interactive --no-init-vscode --setup-dir-name training \
        ${SETUP_EXTRA:-} "$ci/training.conf.json" training
fi

set +eu
. "$top/builds/training/build/init-build-env"
set -eu

case $stage in
    parse)
        bitbake --parse-only
        ;;
    build)
        bitbake "$image"
        ;;
    test)
        cp "$ci/testimage.conf" conf/testimage.conf
        bitbake -R conf/testimage.conf "$image"
        bitbake -R conf/testimage.conf -c testimage "$image"
        resulttool junit tmp/log/oeqa/testresults.json
        ;;
    publish)
        # Only what the release needs, with the revisions that produced it.
        dest=${PUBLISH_DIR:?set PUBLISH_DIR}
        mkdir -p "$dest"
        deploy=$(bitbake-getvar --value DEPLOY_DIR_IMAGE | tail -n 1)
        cp -L "$deploy/$image"-*.rootfs.ext4.zst "$deploy/$image"-*.rootfs.manifest "$dest/"
        cp "$top/builds/training/config/sources-fixed-revisions.json" "$dest/"
        (cd "$dest" && sha256sum -- * >../SHA256SUMS && mv ../SHA256SUMS .)
        ;;
    *)
        echo "unknown stage: $stage" >&2
        exit 2
        ;;
esac
