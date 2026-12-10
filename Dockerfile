# ClipForge YouTube downloader (Hugging Face Docker Space). Rebuild the Space ("Factory rebuild") to get the newest yt-dlp.
FROM node:22-bookworm-slim
RUN apt-get update && apt-get install -y --no-install-recommends ffmpeg python3 python3-pip ca-certificates curl unzip fonts-dejavu-core \
 && rm -rf /var/lib/apt/lists/*
# yt-dlp, plus Deno: yt-dlp needs a JavaScript runtime to read YouTube's player
RUN pip3 install --break-system-packages --no-cache-dir "yt-dlp[default]" \
 && curl -fsSL -o /tmp/deno.zip https://github.com/denoland/deno/releases/latest/download/deno-x86_64-unknown-linux-gnu.zip \
 && unzip -q /tmp/deno.zip -d /usr/local/bin && rm /tmp/deno.zip && deno --version
# bgutil PO-token provider (github.com/Brainicism/bgutil-ytdlp-pot-provider): gives YouTube proof-of-origin tokens so
# cloud addresses pass the bot check. Its HTTP server listens on 127.0.0.1:4416 only; the yt-dlp plugin finds it there.
ARG BGUTIL=2.0.2
RUN apt-get update && apt-get install -y --no-install-recommends git && rm -rf /var/lib/apt/lists/* \
 && git clone --depth 1 --single-branch --branch ${BGUTIL} https://github.com/Brainicism/bgutil-ytdlp-pot-provider.git /opt/bgutil \
 && cd /opt/bgutil/server && npm ci && npx tsc && npm cache clean --force \
 && pip3 install --break-system-packages --no-cache-dir "bgutil-ytdlp-pot-provider==${BGUTIL}"
WORKDIR /app
COPY ytdl.mjs render.mjs server.mjs ./
RUN mkdir -p tools/fonts && ln -s "$(command -v yt-dlp)" tools/yt-dlp && ln -s /usr/bin/ffmpeg tools/ffmpeg && ln -s /usr/bin/ffprobe tools/ffprobe \
 && chown -R 1000:1000 /app
USER 1000
# 512 MB servers: one yt-dlp at a time, and cap the memory of Deno (used by yt-dlp) and Node.
ENV PORT=7860 NODE_ENV=production YTDL_LOW_MEM=1 DENO_V8_FLAGS=--max-old-space-size=160 NODE_OPTIONS=--max-old-space-size=160
EXPOSE 7860
CMD ["sh", "-c", "node --max-old-space-size=192 /opt/bgutil/server/build/main.js & exec node server.mjs"]
