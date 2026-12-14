FROM alpine:3.21
RUN apk add --no-cache iptables curl netcat-openbsd
COPY rules.sh /rules.sh
ENTRYPOINT ["sh", "/rules.sh"]
