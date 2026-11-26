# SPDX-FileCopyrightText: 2025 Contributors to the Media eXchange Layer project.
# SPDX-License-Identifier: Apache-2.0
FROM debian:trixie-slim AS base

RUN apt-get update && apt-get install -y \
   gstreamer1.0-plugins-good \
   gstreamer1.0-plugins-base \
   curl zip unzip tar \
   dumb-init \
   && rm -r /var/lib/apt/lists/*

RUN useradd -m mxl

FROM base AS build
ARG ENABLE_FABRICS=0
ARG ENABLE_FABRICS_EFA=0
ARG GIT_HASH=unknown

RUN apt-get update && apt-get install -y \
    build-essential bison flex \
    cmake ninja-build \
    pkg-config \
    git \
    libgstreamer1.0-dev \
    libgstreamer-plugins-base1.0-dev

RUN [ $ENABLE_FABRICS = 0 ] || (\
	apt-get update && apt-get install -y \
	    autoconf libtool \
	    libibverbs-dev librdmacm-dev \
	&& rm -r /var/lib/apt/lists/*)

RUN [ $ENABLE_FABRICS = 0 ] || (\
	curl -LO https://github.com/ofiwg/libfabric/releases/download/v2.4.0/libfabric-2.4.0.tar.bz2 && \
	tar xf libfabric-2.4.0.tar.bz2 && \
	cd libfabric-2.4.0 && \
	autoreconf -vi && \
	./configure --prefix=/usr \
		--enable-shm \
		--enable-tcp \
		--enable-verbs \
		--enable-udp && \
	make -j$(nproc) && \
	make install && \
	cd .. && \
	rm -r libfabric-2.4.0)

RUN mkdir -p /opt/aws-efa-debs
RUN mkdir -p /opt/aws-efa-debs-dev

RUN [ "$ENABLE_FABRICS_EFA" = 0 ] || (\
	apt-get update && \
	curl -LO https://efa-installer.amazonaws.com/aws-efa-installer-1.48.0.tar.gz && \
	tar xf aws-efa-installer-1.48.0.tar.gz && \
	cd aws-efa-installer && \
	cp -v $(ls DEBS/DEBIAN13/x86_64/libfabric*.deb | grep -v dev_) /opt/aws-efa-debs/ && \
	cp -v $(ls DEBS/DEBIAN13/x86_64/libfabric*.deb | grep dev_) /opt/aws-efa-debs-dev/ && \
	cp -v $(ls DEBS/DEBIAN13/x86_64/rdma-core/*.deb | grep -v dev_) /opt/aws-efa-debs/ && \
	cp -v $(ls DEBS/DEBIAN13/x86_64/rdma-core/*.deb | grep dev_) /opt/aws-efa-debs-dev/ && \
	(dpkg -i /opt/aws-efa-debs/*.deb || apt-get --fix-broken install -y) && \
	(dpkg -i /opt/aws-efa-debs-dev/*.deb || apt-get --fix-broken install -y) && \
	rm -r /var/lib/apt/lists/*)


USER mxl
WORKDIR /home/mxl
ENV VCPKG_ROOT=/home/mxl/vcpkg

RUN git clone https://github.com/microsoft/vcpkg.git "${HOME}/vcpkg" \
    && cd "${HOME}/vcpkg" \
    && ./bootstrap-vcpkg.sh -disableMetrics

RUN mkdir mxl
COPY mxl/CMakeLists.txt mxl/CMakeLists.txt
COPY mxl/CMakePresets.json mxl/CMakePresets.json
COPY mxl/Doxyfile.in mxl/Doxyfile.in
COPY mxl/vcpkg.json mxl/vcpkg.json
COPY mxl/lib mxl/lib
COPY mxl/cmake mxl/cmake
COPY mxl/tools mxl/tools
COPY mxl/utils mxl/utils
RUN sed -i "s/set(GIT_HASH \"unknown\")/set(GIT_HASH $GIT_HASH)/g" mxl/CMakeLists.txt

RUN [ $ENABLE_FABRICS = 0 ] || cmake -S "${HOME}/mxl" --preset Linux-GCC-Release -DCMAKE_INSTALL_PREFIX=/usr -DMXL_ENABLE_FABRICS_OFI=1
RUN [ $ENABLE_FABRICS_EFA = 0 ] || PKG_CONFIG_PATH=/opt/amazon/efa/lib/pkgconfig/ cmake -S "${HOME}/mxl" --preset Linux-GCC-Release -DCMAKE_INSTALL_PREFIX=/usr -DMXL_ENABLE_FABRICS_OFI=1
RUN ([ $ENABLE_FABRICS = 1 ] || [ $ENABLE_FABRICS_EFA = 1 ]) ||  cmake -S "${HOME}/mxl" --preset Linux-GCC-Release -DCMAKE_INSTALL_PREFIX=/usr

RUN ninja -C "${HOME}/mxl/build/Linux-GCC-Release"

USER 0:0
RUN ninja -C "/home/mxl/mxl/build/Linux-GCC-Release" install

FROM base AS mxl
ARG ENABLE_FABRICS=0
ARG ENABLE_FABRICS_EFA=0

COPY --from=build /usr/lib/x86_64-linux-gnu/libmxl* /usr/lib/x86_64-linux-gnu/
COPY --from=build /usr/bin/mxl-* /usr/bin/
COPY --from=build /usr/include/mxl/* /usr/include/mxl/
COPY --from=build /usr/lib/x86_64-linux-gnu/cmake/mxl/* /usr/lib/x86_64-linux-gnu/cmake/mxl/
COPY --from=build /usr/lib/libfabric* /usr/lib/x86_64-linux-gnu/
COPY --from=build /usr/lib/pkgconfig/libfabric* /usr/lib/pkgconfig/
COPY --from=build /usr/bin/fi_* /usr/bin/
COPY --from=build /opt/aws-efa-debs/*.deb /opt/aws-efa-debs/
COPY --from=build /opt/aws-efa-debs-dev/*.deb /opt/aws-efa-debs-dev/

COPY --from=build /usr/include/rdma/fabric.* /usr/include/rdma/
COPY --from=build /usr/include/rdma/fi* /usr/include/rdma/

USER 0:0

RUN [ $ENABLE_FABRICS_EFA = 0 ] || (\
	apt-get update && \
	(dpkg -i /opt/aws-efa-debs/*.deb || apt-get --fix-broken install -y) && \
	(dpkg -i /opt/aws-efa-debs-dev/libfabric*.deb || apt-get --fix-broken install -y) && \
	echo /opt/amazon/efa/lib > /etc/ld.so.conf.d/efa.conf && ldconfig && \
	rm -r /var/lib/apt/lists/*)

RUN [ "$ENABLE_FABRICS" = 0 ] || (\
	apt-get update && apt-get install -y \
	    libibverbs1 librdmacm1t64 \
	&& rm -r /var/lib/apt/lists/*)

USER mxl:mxl
WORKDIR /home/mxl
ENTRYPOINT ["/bin/bash"]
