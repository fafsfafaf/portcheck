#!/usr/bin/env bash
# portcheck — nmap-lite without root. Pure bash + /dev/tcp port scanner with
# banner grabbing and basic service detection.
#
#   bash portcheck.sh <host>                 # top 100 ports
#   bash portcheck.sh <host> 1-1000          # range
#   bash portcheck.sh <host> 22,80,443,8080  # explicit
#   bash portcheck.sh <host> all             # top 1000 ports
#
set -u
VERSION="1.0.0"

if [ -t 1 ]; then
    B=$'\033[1m'; D=$'\033[2m'; R=$'\033[0m'
    G=$'\033[32m'; Y=$'\033[33m'; RED=$'\033[31m'; C=$'\033[36m'
else B=""; D=""; R=""; G=""; Y=""; RED=""; C=""; fi

[ $# -lt 1 ] && { sed -n '2,8p' "$0"; exit 1; }
HOST="$1"
SPEC="${2:-top100}"

# top 100 most common TCP ports (nmap top-100 subset)
TOP100="7 9 13 21 22 23 25 26 37 53 79 80 81 88 106 110 111 113 119 135 139 143 144 179 199 389 427 443 444 445 465 513 514 515 543 544 548 554 587 631 646 873 990 993 995 1025 1026 1027 1028 1029 1110 1433 1720 1723 1755 1900 2000 2001 2049 2121 2717 3000 3128 3306 3389 3986 4444 4899 5000 5009 5051 5060 5101 5190 5357 5432 5631 5666 5800 5900 6000 6001 6646 7070 8000 8008 8009 8080 8081 8443 8888 9100 9999 10000 27017 32768 49152 49153 49154 49155 49156 49157"

case "$SPEC" in
    top100) PORTS="$TOP100" ;;
    all)
        TOP1000="1-1024 1080 1194 1433 1521 2049 2082 2083 2086 2087 2095 2096 2222 2375 2376 2483 3000 3128 3260 3306 3389 4444 4848 5000 5001 5060 5222 5432 5601 5672 5800 5900 5984 6379 7001 7077 7474 8000 8008 8080 8081 8086 8088 8089 8443 8888 9000 9042 9092 9100 9200 9300 9418 9999 10000 11211 15672 25565 27017 28015 28017 50000"
        PORTS=""
        for chunk in $TOP1000; do
            if [[ "$chunk" == *-* ]]; then
                lo="${chunk%-*}"; hi="${chunk#*-}"
                PORTS="$PORTS $(seq "$lo" "$hi")"
            else PORTS="$PORTS $chunk"; fi
        done
        ;;
    *-*)
        lo="${SPEC%-*}"; hi="${SPEC#*-}"
        PORTS="$(seq "$lo" "$hi")"
        ;;
    *,*) PORTS="${SPEC//,/ }" ;;
    *) PORTS="$SPEC" ;;
esac

# basic service map
service_for() {
    case "$1" in
        21) echo "ftp" ;; 22) echo "ssh" ;; 23) echo "telnet" ;;
        25) echo "smtp" ;; 53) echo "dns" ;; 80) echo "http" ;;
        110) echo "pop3" ;; 143) echo "imap" ;; 443) echo "https" ;;
        465) echo "smtps" ;; 587) echo "submission" ;; 993) echo "imaps" ;;
        995) echo "pop3s" ;; 1433) echo "mssql" ;; 1521) echo "oracle" ;;
        2049) echo "nfs" ;; 2375) echo "docker-api" ;; 2376) echo "docker-tls" ;;
        3000) echo "node/grafana" ;; 3306) echo "mysql" ;; 3389) echo "rdp" ;;
        5432) echo "postgres" ;; 5601) echo "kibana" ;; 5672) echo "rabbitmq" ;;
        5900) echo "vnc" ;; 5984) echo "couchdb" ;; 6379) echo "redis" ;;
        7474) echo "neo4j" ;; 8000|8080|8081) echo "http-alt" ;;
        8086) echo "influxdb" ;; 8443) echo "https-alt" ;;
        9000) echo "minio/sonarqube" ;; 9042) echo "cassandra" ;;
        9092) echo "kafka" ;; 9200) echo "elasticsearch" ;;
        11211) echo "memcached" ;; 27017) echo "mongodb" ;;
        *) echo "?" ;;
    esac
}

# grab banner via /dev/tcp with 2s timeout
banner_for() {
    local h="$1" p="$2" line=""
    case "$p" in
        80|8080|8000|8081)
            line=$(timeout 2 bash -c "exec 3<>/dev/tcp/$h/$p; printf 'GET / HTTP/1.0\r\nHost: $h\r\n\r\n' >&3; head -c 200 <&3" 2>/dev/null \
                  | tr -d '\r' | grep -i '^Server:' | head -1)
            ;;
        22) line=$(timeout 2 bash -c "exec 3<>/dev/tcp/$h/$p; head -c 100 <&3" 2>/dev/null | head -1) ;;
        21|25|110|143|587)
            line=$(timeout 2 bash -c "exec 3<>/dev/tcp/$h/$p; head -c 200 <&3" 2>/dev/null | head -1) ;;
        443|8443)
            if command -v openssl >/dev/null 2>&1; then
                line=$(timeout 3 openssl s_client -connect "$h:$p" -servername "$h" </dev/null 2>/dev/null \
                       | awk '/subject=/{gsub("subject=","",$0); print; exit}')
            fi
            ;;
    esac
    echo "$line" | tr -d '\0' | cut -c1-80
}

printf '\n%sportcheck v%s%s · scanning %s%s%s\n' "$B" "$VERSION" "$R" "$C" "$HOST" "$R"
START=$(date +%s)
OPEN=0
SCANNED=0

# parallel scan with xargs
SCAN_RESULTS=$(echo $PORTS | tr ' ' '\n' | sort -nu | xargs -P 100 -I{} bash -c '
    p="{}"; h="'"$HOST"'"
    if timeout 1 bash -c "exec 3<>/dev/tcp/$h/$p" 2>/dev/null; then
        echo "OPEN $p"
    fi
')

# Render in port order
printf '\n  %s%-7s %-18s %s%s\n' "$B" "PORT" "SERVICE" "BANNER" "$R"
printf '  %s──────  ────────────────  ─────────────────────────────────────%s\n' "$D" "$R"

echo "$SCAN_RESULTS" | awk '/^OPEN/{print $2}' | sort -n | while read -r port; do
    [ -z "$port" ] && continue
    svc=$(service_for "$port")
    bnr=$(banner_for "$HOST" "$port")
    printf '  %s%-6s%s  %-16s  %s%s%s\n' "$G" "$port" "$R" "$svc" "$D" "${bnr:-—}" "$R"
    OPEN=$((OPEN+1))
done

TOTAL=$(echo "$PORTS" | wc -w)
ELAPSED=$(( $(date +%s) - START ))
OPEN_COUNT=$(echo "$SCAN_RESULTS" | grep -c OPEN)
printf '\n  %sscanned %d ports · %d open · %ss%s\n\n' "$D" "$TOTAL" "$OPEN_COUNT" "$ELAPSED" "$R"
