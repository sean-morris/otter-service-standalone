#!/bin/sh
# Keep the otter-grade image cache, but evict oldest images once the docker volume passes HIGH%.
HIGH=${PRUNE_HIGH_PCT:-80}
LOW=${PRUNE_LOW_PCT:-65}
MOUNT=${DOCKER_CACHE_MOUNT:-/docker-cache}

used() { df -P "$MOUNT" | awk 'NR==2 {sub("%", "", $5); print $5}'; }

pct=$(used)
case "$pct" in
    ''|*[!0-9]*) echo "$(date '+%F %T') cannot read disk usage of ${MOUNT}; not pruning"; exit 1 ;;
esac
echo "$(date '+%F %T') start: ${MOUNT} at ${pct}%"
[ "$pct" -lt "$HIGH" ] && exit 0

docker container prune -f
docker image prune -f
docker builder prune -af
echo "$(date '+%F %T') after dangling prune: $(used)%"

docker images otter-grade --format '{{.CreatedAt}}|{{.ID}}|{{.Repository}}:{{.Tag}}' | sort | \
while IFS='|' read -r created id ref; do
    [ "$(used)" -lt "$LOW" ] && break
    echo "$(date '+%F %T') rmi ${ref} (created ${created})"
    docker rmi -f "$id" > /dev/null
done
docker image prune -f > /dev/null
echo "$(date '+%F %T') done: $(used)%"
