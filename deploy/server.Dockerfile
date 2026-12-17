FROM node:26-bookworm-slim
WORKDIR /srv/niumaverse
COPY --chown=node:node . ./
RUN mkdir -p /var/lib/niumaverse && chown node:node /var/lib/niumaverse
ENV HOST=0.0.0.0 PORT=4173 NIUMA_DB=/var/lib/niumaverse/server.sqlite
USER node
EXPOSE 4173
CMD ["node", "server.cjs"]
