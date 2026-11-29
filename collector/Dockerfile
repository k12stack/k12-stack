# K12 Stack network collector: a small container that runs inside the district network.
FROM python:3.12-alpine
RUN apk add --no-cache net-snmp-tools iputils && adduser -D -u 10001 k12 && mkdir /data && chown k12 /data
COPY k12_netscan.py /app/k12_netscan.py
USER k12
VOLUME /data
ENTRYPOINT ["python3", "/app/k12_netscan.py"]
