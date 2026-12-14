#!/bin/sh
set -eu
# These chains exist only in this container's network namespace, shared with Scrapper.
iptables -N TRACKER_IN 2>/dev/null || true
iptables -N TRACKER_OUT 2>/dev/null || true
iptables -F TRACKER_IN
iptables -F TRACKER_OUT
iptables -C INPUT -j TRACKER_IN 2>/dev/null || iptables -A INPUT -j TRACKER_IN
iptables -C OUTPUT -j TRACKER_OUT 2>/dev/null || iptables -A OUTPUT -j TRACKER_OUT
iptables -A TRACKER_IN -i lo -j ACCEPT
iptables -A TRACKER_IN -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT
iptables -A TRACKER_IN -s 172.30.10.10 -p tcp --dport 8081 -j ACCEPT
iptables -A TRACKER_IN -j REJECT
iptables -A TRACKER_OUT -o lo -j ACCEPT
iptables -A TRACKER_OUT -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT
iptables -A TRACKER_OUT -d 127.0.0.11 -p udp --dport 53 -j ACCEPT
iptables -A TRACKER_OUT -d 127.0.0.11 -p tcp --dport 53 -j ACCEPT
iptables -A TRACKER_OUT -d 172.30.20.0/24 -p tcp --dport 5432 -j ACCEPT
iptables -A TRACKER_OUT -d 172.30.40.0/24 -p tcp --dport 9092 -j ACCEPT
# Only public HTTPS for GitHub / Stack Overflow; private destinations are excluded first.
iptables -A TRACKER_OUT -d 10.0.0.0/8 -j REJECT
iptables -A TRACKER_OUT -d 172.16.0.0/12 -j REJECT
iptables -A TRACKER_OUT -d 192.168.0.0/16 -j REJECT
iptables -A TRACKER_OUT -d 169.254.0.0/16 -j REJECT
iptables -A TRACKER_OUT -p tcp --dport 443 -j ACCEPT
iptables -A TRACKER_OUT -j REJECT
# Compose networks are IPv4-only; also close IPv6 in the shared namespace.
ip6tables -P INPUT DROP
ip6tables -P OUTPUT DROP
touch /tmp/ready
exec sleep infinity
