# Static calculator served by nginx.
FROM nginx:1.30-alpine

# Pull the latest Alpine security fixes (openssl, curl, libxml2, brotli, zlib)
# so the image does not wait for the next upstream nginx rebuild.
RUN apk upgrade --no-cache

COPY index.html /usr/share/nginx/html/index.html
COPY src/ /usr/share/nginx/html/src/
COPY public/ /usr/share/nginx/html/public/

EXPOSE 80

HEALTHCHECK --interval=30s --timeout=3s --retries=3 \
  CMD wget -q -O /dev/null http://127.0.0.1/ || exit 1
