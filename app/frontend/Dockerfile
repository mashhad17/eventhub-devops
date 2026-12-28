# Alpine's nginx package gets security fixes sooner than the ready-made nginx image (found by Trivy).
FROM alpine:3.24
RUN apk upgrade --no-cache && apk add --no-cache nginx
COPY nginx.conf /etc/nginx/nginx.conf
COPY index.html /usr/share/nginx/html/
COPY css /usr/share/nginx/html/css
COPY js /usr/share/nginx/html/js
# The pipeline passes its build tag so the website shows which build is live.
ARG APP_VERSION=dev
RUN printf '{"version":"%s"}\n' "$APP_VERSION" > /usr/share/nginx/html/version.json
# Non-root, so nginx listens on 8080 instead of 80.
USER 101
EXPOSE 8080
CMD ["nginx", "-e", "/dev/stderr", "-g", "daemon off;"]
