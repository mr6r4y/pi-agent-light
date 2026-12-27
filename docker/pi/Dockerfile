FROM node:24-slim

RUN apt-get update && apt-get install -y --no-install-recommends \
	autoconf automake autotools-dev binutils-arm-none-eabi bison bsdextrautils \
	build-essential bundler cmake curl elfutils fd-find flex fonts-roboto fuse3 \
	gcc-arm-none-eabi gh ghostscript git htop imagemagick iproute2 jq libasound2 \
	libatk-bridge2.0-0 libatk1.0-0 libatspi2.0-0 libcairo2 libcups2 \
	libcurl4-openssl-dev libdbus-1-3 libdebuginfod-dev libdrm2 libexpat1-dev \
	libffi-dev libfuse3-dev libgbm1 libgmp-dev libjansson-dev liblzma-dev \
	libmpfr-dev libncurses-dev libnewlib-arm-none-eabi libnspr4 libnss3 \
	libpango-1.0-0 libpangoft2-1.0-0 xz-utils libreadline-dev libreoffice \
	libseccomp-dev libssl-dev libtool libtool-bin libusb-1.0-0-dev libx11-6 \
	libxcomposite1 libxdamage1 libxext6 libxfixes3 libxi6 libxkbcommon0 \
	libxml2-dev libxrandr2 libxrender1 libxshmfence1 libxtst6 libyaml-dev \
	libzip-dev libzstd-dev meson nasm net-tools ninja-build patchelf pkg-config \
	pocl-opencl-icd python3 python3-dev python3-pip python3-venv ripgrep \
	ruby-dev ruby-full ssh sshpass texinfo unzip usbmuxd usbutils wget \
	xclip xdg-utils xsel ca-certificates zip zlib1g zlib1g-dev

USER root
WORKDIR /root

RUN mkdir -p /root/install

# Global npm prefix so we don't need root
RUN mkdir -p /root/.npm-global \
	&& npm config set prefix /root/.npm-global

ENV PATH="/root/.npm-global/bin:${PATH}"
# Pi loads TypeScript extensions through jiti. Expose globally installed npm
# packages to its module resolver.
ENV NODE_PATH="/root/.npm-global/lib/node_modules"

ARG TMUX_INSTALL_DATE="20260807"
COPY install/install-tmux.sh /root/install/
RUN /root/install/install-tmux.sh

RUN ln -s /opt/go-root /root/go
RUN ln -s /opt/rustup /root/.rustup
RUN ln -s /opt/cargo /root/.cargo
RUN mkdir -p /root/.cache/ && ln -s /opt/crawl4ai/ms-playwright /root/.cache/ms-playwright

RUN mkdir -p /root/.config/ && ln -s /root/.pi/nvim /root/.config/nvim

COPY tmux.conf /root/.tmux.conf
RUN git clone https://github.com/tmux-plugins/tpm /root/.tmux/plugins/tpm && /root/.tmux/plugins/tpm/bin/install_plugins
RUN mkdir -p /root/.config/
RUN ln -s /root/.pi/workmux /root/.config/
RUN rm /root/.tmux.conf && ln -s /root/.pi/tmux/tmux.conf /root/.tmux.conf

RUN mkdir -p /root/.config/ptpython/
COPY ptpython/config.py /root/.config/ptpython/

# Pi agent and extensions
RUN npm install -g @mariozechner/pi-coding-agent
RUN pi install npm:pi-web-providers
RUN pi install npm:pi-md-export
RUN pi install npm:pi-crawl4ai
RUN pi install npm:pi-commandcode-provider
RUN pi install npm:pi-codex-image-gen
RUN npm install -g @llamaindex/liteparse

RUN mkdir -p /root/pi-agent-ext/

ARG PI_SUBA_INSTALL_DATE="20261029"
RUN cd /root/pi-agent-ext && git clone https://github.com/mr6r4y/pi-suba.git && npm --prefix /root/pi-agent-ext/pi-suba ci \
   --omit=dev \
   --legacy-peer-deps \
   --ignore-scripts \
   --no-audit \
   --no-fund
RUN pi install /root/pi-agent-ext/pi-suba

ARG UPDATE_DATE="0"
RUN pi update

# Remove installation caches and temporary build artifacts. Keep the
# Playwright cache because it contains the Chromium runtime.
RUN apt-get clean \
	&& rm -rf \
		/var/lib/apt/lists/* \
		/var/cache/apt/* \
		/root/.npm \
		/root/go/pkg \
		/root/.gradle/caches \
		/root/.gradle/daemon \
		/root/.gradle/native \
		/root/rustup.sh \
	&& find /root/.cache -mindepth 1 -maxdepth 1 \
		! -name ms-playwright -exec rm -rf -- {} + \
	&& find /tmp /var/tmp -mindepth 1 -delete

VOLUME ["/w"]
VOLUME ["/r"]
VOLUME ["/root/.pi"]

RUN mkdir /wsp
RUN ln -s /wsp/lldbbites /root/l
RUN ln -s /wsp/fridabites /root/f

RUN ln -s /root/.pi/pixel-mcp /root/.config/

RUN mkdir -p /root/.local/bin
RUN ln -s /root/.pi/bin/pi-dr /root/.local/bin/
RUN ln -s /root/.pi/bin/pi-web /root/.local/bin/

RUN git config --global --add safe.directory '*'

COPY profile /root/.profile
COPY bashrc /root/.bashrc
COPY env.sh /root/
COPY run.sh /root/
COPY run-notmux.sh /root/
COPY run-cmd.sh /root/

WORKDIR /w

ENTRYPOINT ["/root/run.sh"]
