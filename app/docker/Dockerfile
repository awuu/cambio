FROM node:24-alpine
WORKDIR /app
COPY server.js ./
COPY web ./web
USER node
CMD ["node", "server.js", "serve"]
