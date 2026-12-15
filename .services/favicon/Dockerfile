FROM python:3.14.11-alpine3.25

COPY rootfs /

ENV PYTHONUNBUFFERED=1
USER nobody
EXPOSE 8000
CMD ["python", "/opt/favicon/server.py"]
