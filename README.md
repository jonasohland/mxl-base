# mxl-base

Docker images that contain a build of [MXL](https://github.com/dmf-mxl/mxl) (Media eXchange Layer).
MXL is included as a git submodule in `mxl/`.

The images are based on `debian:trixie-slim` and contain:

- the MXL shared libraries (`libmxl*`)
- the MXL headers and CMake package files
- the MXL command line tools (`mxl-info`, `mxl-gst-testsrc`, `mxl-gst-sink`, ...)
- GStreamer base and good plugins

The default user is `mxl` and the entrypoint is `/bin/bash`.

## Images

Images are published to Docker Hub:

```
jonasohland/mxl:<version>[-fabrics][-efa]
```

`<version>` is the short git hash of the MXL commit in the `mxl` submodule.

| Tag                           | Contents                                                   |
| ----------------------------- | ---------------------------------------------------------- |
| `<version>`                   | MXL without fabrics support                                |
| `<version>-fabrics`           | MXL with fabrics support, using libfabric 2.4.0 (shm, tcp, udp, verbs providers) |
| `<version>-fabrics-efa`       | MXL with fabrics support, using libfabric and rdma-core from the AWS EFA installer 1.48.0 |

The fabrics images also contain the libfabric tools (`fi_*`) and the `mxl-fabrics-*` tools.
The images are built for `x86_64` only.

## Usage

```sh
docker run --rm -it jonasohland/mxl:<version>
```

MXL processes exchange data through a shared directory (the MXL domain).
To share a domain between containers, mount the same directory into each container.
For example, with a tmpfs on the host:

```sh
docker run --rm -it -v /dev/shm/mxl:/domain jonasohland/mxl:<version> \
    -c "mxl-info -d /domain"
```

You can also use an image as a base for your own MXL application:

```dockerfile
FROM jonasohland/mxl:<version>
COPY my-app /usr/bin/my-app
```

## Building

Clone the repository with the submodule:

```sh
git clone --recursive <repository-url>
cd mxl-base
```

Build all three variants:

```sh
./build.sh
```

This tags the images as `jonasohland/mxl:<hash>`, `jonasohland/mxl:<hash>-fabrics` and `jonasohland/mxl:<hash>-fabrics-efa`.

To build a single variant, call `docker build` directly:

```sh
docker build --build-arg GIT_HASH=$(git -C mxl rev-parse --short HEAD) \
    --build-arg ENABLE_FABRICS=1 -t mxl:fabrics .
```

Build arguments:

| Argument             | Default   | Description                                         |
| -------------------- | --------- | --------------------------------------------------- |
| `ENABLE_FABRICS`     | `0`       | Build libfabric from source and enable MXL fabrics  |
| `ENABLE_FABRICS_EFA` | `0`       | Use libfabric from the AWS EFA installer and enable MXL fabrics |
| `GIT_HASH`           | `unknown` | Version string compiled into MXL                    |

To update MXL, move the submodule to a new commit and run `./build.sh` again.

## License

The Dockerfile is licensed under Apache-2.0. MXL is licensed under its own terms, see `mxl/LICENSE.txt`.
