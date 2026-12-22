ARG NODE_VERSION=18.17.0
ARG NGINX_VERSION=1.27-alpine
FROM node:${NODE_VERSION}-alpine AS build
WORKDIR /app
COPY package.json package-lock.json ./
RUN CYPRESS_INSTALL_BINARY=0 npm ci --legacy-peer-deps
COPY public/ ./public/
COPY src/ ./src/
COPY tsconfig.json ./tsconfig.json
ARG REACT_APP_BACKEND_URL=/api
ENV REACT_APP_BACKEND_URL=${REACT_APP_BACKEND_URL}
ENV CI=false
RUN npm run build

FROM nginx:${NGINX_VERSION}
COPY --from=build /app/build/ /usr/share/nginx/html/
COPY nginx.conf /etc/nginx/conf.d/default.conf
EXPOSE 80
