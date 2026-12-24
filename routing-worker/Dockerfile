# K12 Stack routing worker: a small container that runs beside the district's routing engine. Points and counts only; outbound HTTPS only.
FROM python:3.12-alpine
RUN adduser -D -u 10001 k12 && mkdir /data && chown k12 /data
COPY k12_routing_worker.py k12_map_loader.py /app/
USER k12
VOLUME /data
ENTRYPOINT ["python3", "/app/k12_routing_worker.py"]
