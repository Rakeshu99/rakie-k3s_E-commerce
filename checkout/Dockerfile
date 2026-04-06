FROM node:20-alpine
RUN addgroup -S appgroup && adduser -S appuser -G appgroup
WORKDIR /app
COPY package*.json ./
RUN npm install --production
COPY server.js .
USER appuser
EXPOSE 3001
HEALTHCHECK --interval=15s --timeout=3s \
  CMD wget -qO- http://localhost:3001/health || exit 1
CMD ["node", "server.js"]
