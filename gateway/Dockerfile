# K12 Stack energy gateway: a small container that runs inside the district network. Read only; outbound HTTPS only.
FROM python:3.12-alpine
RUN adduser -D -u 10001 k12 && mkdir /data && chown k12 /data
COPY k12_energy_gateway.py /app/k12_energy_gateway.py
USER k12
VOLUME /data
ENTRYPOINT ["python3", "/app/k12_energy_gateway.py"]
