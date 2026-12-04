# ---------------------------------------------------------------
# AgendaTurnos: sitio estático servido por Nginx
# ---------------------------------------------------------------
FROM nginx:alpine

# Datos de la versión que se publican en verificacion.html
ARG APP_VERSION=1.0.0
ARG GIT_SHA=local
ARG BUILD_DATE=sin-fecha

LABEL org.opencontainers.image.title="agendaturnos-web" \
      org.opencontainers.image.version="${APP_VERSION}" \
      org.opencontainers.image.revision="${GIT_SHA}"

# Copia SOLO el contenido del sitio (sin archivos del repositorio)
COPY src/ /usr/share/nginx/html/

# Inserta versión, commit y fecha en la página de verificación
RUN sed -i \
      -e "s/__APP_VERSION__/${APP_VERSION}/" \
      -e "s/__GIT_SHA__/${GIT_SHA}/" \
      -e "s/__BUILD_DATE__/${BUILD_DATE}/" \
      /usr/share/nginx/html/verificacion.html

EXPOSE 80

# Verificación de la imagen: la ruta de verificación debe declarar ESTADO: OK
HEALTHCHECK --interval=10s --timeout=3s --start-period=5s --retries=3 \
  CMD wget -qO- http://127.0.0.1/verificacion.html | grep -q "ESTADO: OK" || exit 1
