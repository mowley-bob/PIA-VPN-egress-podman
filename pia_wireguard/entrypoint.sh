#!/bin/bash
set -eo pipefail
cleanup () {
    echo -- exiting, cleanup
    echo > /var/tmp/port
    echo > /config/ports/forwarded-port
}
# Call cleanup on any exit.
trap cleanup EXIT ERR SIGINT SIGTERM


echo "[VPN] Starting WireGuard and NAT-PMP/DNAT setup..."
 
echo > /etc/resolf.conf
### --------------------------
### 2. Start WireGuard
### --------------------------
echo "[VPN] Bringing up pia..."
if [[ -n "$PIA_PASS" && -f "$PIA_PASS" ]]
then
    export PIA_PASS=`cat ${PIA_PASS}`
fi
pia-wg-config --region ${PREFERRED_REGION} --outfile /etc/wireguard/pia.conf ${PIA_USER} ${PIA_PASS} && \
    wg-quick up pia

# add route to host.containers.internal (host machine in a podman container)
# ip route add `grep -w 'host.containers.internal' /etc/hosts | cut -f1` dev eth0
# leave only the VPN DNS server in resolv.conf
grep --fixed-strings '10.0.' /etc/resolv.conf > /tmp/resolv.conf && cat /tmp/resolv.conf > /etc/resolv.conf && rm /tmp/resolv.conf
### --------------------------
### 3. Setup outbound NAT (masquerade)
### --------------------------
# echo "[VPN] Adding NAT masquerade rule..."
# iptables -t nat -A POSTROUTING -o wg0 -j MASQUERADE
echo -e 'wg-quick up executed....\n'
sleep 2
### --------------------------
### 6. Request forwarded port from PIA (Private Internet Access)
### --------------------------
echo "[VPN] Requesting port-forward via Rest API..."
cd /usr/local/bin && env $(grep -v '^#' /etc/wireguard/pia.env | xargs) \
    /usr/local/bin/port_forwarding.sh &

echo "wait 10 seconds for port to come up"
sleep 10
FORWARDED_PORT=`cut -f 1 -d ' ' /var/tmp/port`


### --------------------------
### 7. Setup DNAT for qBittorrent
### --------------------------
# QBIT_IP="172.18.10.10"

echo "$FORWARDED_PORT" is now in /config/ports/forwarded-port
mkdir -p /config/ports && echo "$FORWARDED_PORT" > /config/ports/forwarded-port
echo -e '\n\nAdding route to 192.168.1.0/24\n\n'

DEFAULT_VIA=`ip route show table main | grep 'default via' | cut -f 3 -d ' '`
ip route add 192.168.1.0/24 via ${DEFAULT_VIA} dev tap0 
echo 'Route added, port-forwarded, egress happening!'
# We no longer need DNAT since we're binding to the vpn-egress container network
# if [ "$QBIT_PORT" != "0" ]; then
#     echo "[VPN] Creating DNAT rule for qBittorrent..."
#     iptables -A FORWARD -p udp -d $QBIT_IP --dport $QBIT_PORT -j ACCEPT
#     echo "udp rule added"
#     iptables -A FORWARD -p tcp -d $QBIT_IP --dport $QBIT_PORT -j ACCEPT
#     echo "tcp rule added"
#     iptables -t nat -A PREROUTING -i pia -p tcp --dport $QBIT_PORT -j DNAT --to-destination $QBIT_IP:$QBIT_PORT -v
#     echo "natted tcp"
#     iptables -t nat -A PREROUTING -i pia -p udp --dport $QBIT_PORT -j DNAT --to-destination $QBIT_IP:$QBIT_PORT -v
#     echo "[VPN] DNAT created: $PORT -> $QBIT_IP:$QBIT_PORT"
# else
#     echo "[VPN] No forwarded port, skipping DNAT"
# fi

### --------------------------
### 8. Keep container alive / execute CMD
### --------------------------
echo "[VPN] Startup complete. Executing CMD: wait"

# portmap keep alive is already running in the background 

wait
