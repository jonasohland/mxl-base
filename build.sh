#! /bin/bash

set -e

git_hash="$(git -C mxl rev-parse --short HEAD)"

docker build --build-arg "GIT_HASH=${git_hash}" -t "jonasohland/mxl:${git_hash}" . || exit 1
docker build --build-arg ENABLE_FABRICS=1 --build-arg "GIT_HASH=${git_hash}" -t "jonasohland/mxl:${git_hash}-fabrics" .
docker build --build-arg ENABLE_FABRICS_EFA=1 --build-arg "GIT_HASH=${git_hash}" -t "jonasohland/mxl:${git_hash}-fabrics-efa" .
