#!/usr/bin/env bash
# Tries the host firewall (firewall.nft) on a small network made for the test, in network
# namespaces of its own, so that nothing of this machine's network is touched. Run as root; needs
# ip (iproute2), nft and nc (netcat-openbsd). CI runs it (job `image`).
#
#   sudo deploy/linux/firewall-test.sh
#
# The network: a home network 192.168.50.0/24 with a router (.1, which also stands for the
# internet, as 203.0.113.1), another machine at home (.20) and the server (.10); behind the server,
# a container (172.30.0.2), whose packets the server forwards as Docker's would be. The firewall is
# loaded in the server's namespace only.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
[ "$(id -u)" = 0 ] || { echo "run it as root" >&2; exit 1; }
p="ppfw$$"
srv="$p-srv" rtr="$p-rtr" pc="$p-pc" ctr="$p-ctr"
work="$(mktemp -d)"

cleanup() {
  # the listeners die with their namespaces' processes
  for ns in "$srv" "$rtr" "$pc" "$ctr"; do
    ip netns pids "$ns" 2> /dev/null | xargs -r kill 2> /dev/null || true
    ip netns del "$ns" 2> /dev/null || true
  done
  rm -rf "$work"
}
trap cleanup EXIT

in_ns() { local ns="$1"; shift; ip netns exec "$ns" "$@"; }
for ns in "$srv" "$rtr" "$pc" "$ctr"; do
  ip netns add "$ns"
  in_ns "$ns" ip link set lo up
done

# the home network: a bridge in the router's namespace
in_ns "$rtr" ip link add br0 type bridge
in_ns "$rtr" ip link set br0 up
in_ns "$rtr" ip addr add 192.168.50.1/24 dev br0
# the internet's address, on the router itself
in_ns "$rtr" ip addr add 203.0.113.1/32 dev lo
plug() { # namespace, its interface's name, its address
  ip link add "$2" netns "$1" type veth peer name "p-$2" netns "$rtr"
  in_ns "$rtr" ip link set "p-$2" master br0 up
  in_ns "$1" ip link set "$2" up
  in_ns "$1" ip addr add "$3/24" dev "$2"
  in_ns "$1" ip route add default via 192.168.50.1
}
plug "$srv" lan0 192.168.50.10
plug "$pc" eth0 192.168.50.20
# the container behind the server
ip link add cbr0 netns "$srv" type veth peer name eth0 netns "$ctr"
in_ns "$srv" ip link set cbr0 up
in_ns "$srv" ip addr add 172.30.0.1/24 dev cbr0
in_ns "$ctr" ip link set eth0 up
in_ns "$ctr" ip addr add 172.30.0.2/24 dev eth0
in_ns "$ctr" ip route add default via 172.30.0.1
in_ns "$srv" sysctl -q -w net.ipv4.ip_forward=1
in_ns "$rtr" ip route add 172.30.0.0/24 via 192.168.50.10
in_ns "$pc" ip route add 172.30.0.0/24 via 192.168.50.10

listen() { in_ns "$1" nc -lk "$2" "$3" > /dev/null 2>&1 & }
listen "$rtr" 192.168.50.1 53   # the router's DNS
listen "$rtr" 192.168.50.1 80   # the router's own pages
listen "$rtr" 203.0.113.1 443   # the internet
listen "$pc" 192.168.50.20 80   # another machine at home
listen "$srv" 0.0.0.0 22        # the server's SSH
listen "$srv" 0.0.0.0 8080      # something else that listens on the server
listen "$ctr" 172.30.0.2 8080   # the server's port inside its container
sleep 0.5

reaches() { in_ns "$1" timeout 2 bash -c "exec 3<>/dev/tcp/$2/$3" 2> /dev/null; }
failures=0
expect() { # yes|no, from, address, port, what
  local got=no
  reaches "$2" "$3" "$4" && got=yes
  if [ "$got" = "$1" ]; then
    echo "ok    $5: $got"
  else
    echo "WRONG $5: $got, expected $1"
    failures=$((failures + 1))
  fi
}

echo "without the firewall, everything connects:"
expect yes "$srv" 192.168.50.20 80 "the server to another machine at home"
expect yes "$ctr" 192.168.50.20 80 "a container to another machine at home"
expect yes "$pc" 192.168.50.10 8080 "a machine at home to a port of the server"
expect yes "$ctr" 203.0.113.1 443 "a container to the internet"
expect yes "$pc" 172.30.0.2 8080 "a machine at home to a container"

sed -e 's/@LAN_IF@/lan0/' -e 's/@LAN_SERVICES@/192.168.50.1/' "$HERE/firewall.nft" > "$work/firewall.nft"
in_ns "$srv" nft -f "$work/firewall.nft"
# loaded twice, as a reload does
in_ns "$srv" nft -f "$work/firewall.nft"

echo "with the firewall:"
expect no "$srv" 192.168.50.20 80 "the server to another machine at home"
expect no "$srv" 192.168.50.1 80 "the server to the router's own pages"
expect yes "$srv" 192.168.50.1 53 "the server to the router's DNS"
expect yes "$srv" 203.0.113.1 443 "the server to the internet"
expect no "$ctr" 192.168.50.20 80 "a container to another machine at home"
expect no "$ctr" 192.168.50.1 80 "a container to the router's own pages"
expect no "$ctr" 192.168.50.1 53 "a container to the router's DNS"
expect yes "$ctr" 203.0.113.1 443 "a container to the internet"
expect no "$ctr" 172.30.0.1 22 "a container to the server's SSH"
expect yes "$pc" 192.168.50.10 22 "a machine at home to the server's SSH"
expect no "$pc" 192.168.50.10 8080 "a machine at home to another port of the server"
expect no "$pc" 172.30.0.2 8080 "a machine at home to a container"

[ "$failures" = 0 ] || { echo "firewall test FAILED: $failures wrong"; exit 1; }
echo "firewall test passed"
