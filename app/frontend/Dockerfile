# Unprivileged nginx: runs as a non-root user, so it listens on 8080 instead of 80.
FROM nginxinc/nginx-unprivileged:stable-alpine
COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY index.html /usr/share/nginx/html/
COPY css /usr/share/nginx/html/css
COPY js /usr/share/nginx/html/js
# The pipeline passes its build tag so the website shows which build is live.
ARG APP_VERSION=dev
USER root
RUN printf '{"version":"%s"}\n' "$APP_VERSION" > /usr/share/nginx/html/version.json
USER nginx
EXPOSE 8080
