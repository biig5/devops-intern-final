FROM nginx:1.27-alpine-slim

ARG BUILD_SHA=unknown

COPY nginx.conf /etc/nginx/nginx.conf
COPY index.html /usr/share/nginx/html/index.html

RUN sed -i "s/__BUILD_SHA__/${BUILD_SHA}/g" /etc/nginx/nginx.conf /usr/share/nginx/html/index.html \
    && chown -R nginx:nginx /usr/share/nginx/html

USER 101:101

EXPOSE 8080

HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
    CMD ["sh", "-c", "wget -q --spider http://127.0.0.1:8080/healthz || exit 1"]

CMD ["nginx", "-g", "daemon off;"]
