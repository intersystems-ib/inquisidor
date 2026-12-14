#!/bin/sh
# iris-main runs this after initializing durable %SYS. Never touches databases.
set -eu

provider_source=/usr/irissys/mgr/python/iris_automl
if [ -z "${ISC_DATA_DIRECTORY:-}" ]; then
    exit 0
fi
provider_parent="${ISC_DATA_DIRECTORY%/}/mgr/python"
provider_target="$provider_parent/iris_automl"

test -d "$provider_source/Classifiers"
test -d "${ISC_DATA_DIRECTORY%/}/mgr"
mkdir -p "$provider_parent"
if [ -L "$provider_target" ]; then
    if [ "$(readlink "$provider_target")" != "$provider_source" ]; then
        echo "AutoML: the durable provider link points to a different installation." >&2
        exit 1
    fi
elif [ -e "$provider_target" ]; then
    echo "AutoML: a provider already exists at $provider_target; refusing to replace it." >&2
    exit 1
else
    ln -s "$provider_source" "$provider_target"
fi
