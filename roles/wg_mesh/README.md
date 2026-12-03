# Role `wg_mesh`

One member of a WireGuard mesh: every member talks to every other directly (no hub), each over its own `[Peer]`.
The mesh is the cluster's second network: Slurm and NFS use its addresses, while SSH and everything else stay on
the machines' own. The role installs `wireguard-tools`, writes `/etc/wireguard/<interface>.conf` (0600: it holds the
private key) and enables `wg-quick@<interface>`. A changed file is applied with `wg syncconf`: peers come and go
without the interface going down.

## Variables

| Variable | Default | What |
|---|---|---|
| `wg_mesh_address` | **required** | the member's mesh address with the mesh's prefix (`198.51.100.1/24`) |
| `wg_mesh_private_key` | **required**, secret | the member's private key (`wg genkey`); never logged |
| `wg_mesh_members` | **required** | every member, this one too: `{name, address, endpoint, public_key, keepalive}` (below) |
| `wg_mesh_name` | `inventory_hostname` | this member's `name` in `wg_mesh_members`: left out of its own file |
| `wg_mesh_interface` | `wg-mesh` | the interface, the file's name, the unit `wg-quick@<interface>` |
| `wg_mesh_port` | `51820` | the UDP port every member listens on |
| `wg_mesh_mtu` | `1420` | 1500 less WireGuard's 80 bytes (IPv6 outer header); lower under a smaller path |

A member of `wg_mesh_members`:

- `name`: as `wg_mesh_name` on that member
- `address`: its mesh address, no prefix; its `AllowedIPs` is `<address>/32` (only its own address is taken from it)
- `endpoint`: `<address>:<port>` on the machines' own network. An IP address: `wg-quick` resolves a name once at
  start and fails if DNS is not up yet. Optional (a member nobody can reach first)
- `public_key`: its public key (`wg pubkey`)
- `keepalive`: optional, seconds (25 is usual). Set it, in the list a member gets, for the peers that member must
  hold the way open to: a firewall that lets it out and nothing in forgets the flow after its UDP timeout, and the
  other side could never send first again

The list may differ per member only in `keepalive`. The role refuses (its first task): a name, an address or a
public key twice; this member missing, or its address not `wg_mesh_address`'s; and a private key whose public
half is not this member's `public_key` (checked with `wg pubkey` before the file is written).

## By hand

The keys, once per member (on any machine with `wireguard-tools`; the private key goes only to its member):

```
umask 077; wg genkey > node-a.key; wg pubkey < node-a.key > node-a.pub
```

On each member:

```
sudo apt-get install -y wireguard-tools
sudo install -d -m 0700 /etc/wireguard
sudo tee /etc/wireguard/wg-mesh.conf >/dev/null <<'END'
[Interface]
Address = 198.51.100.1/24
ListenPort = 51820
MTU = 1420
PrivateKey = <node-a's private key>

# node-b
[Peer]
PublicKey = <node-b's public key>
AllowedIPs = 198.51.100.2/32
Endpoint = 192.0.2.2:51820
PersistentKeepalive = 25        # only where this member must keep the way open
END
sudo chmod 0600 /etc/wireguard/wg-mesh.conf
sudo systemctl enable --now wg-quick@wg-mesh
```

A change later, without dropping the links: `sudo bash -c 'wg syncconf wg-mesh <(wg-quick strip wg-mesh)'`.
`syncconf` does not take `Address` or `MTU` (they are `wg-quick`'s, not WireGuard's): a change of those is
`sudo systemctl restart wg-quick@wg-mesh` (every link drops for a moment).

## Checking it

- `sudo wg show wg-mesh`: each peer's `latest handshake` (under two minutes while traffic or a keepalive runs;
  none at all: the peer never answered) and `transfer`
- `ping -c 2 -M do -s 1392 198.51.100.2`: a full packet (1392 + 28 = 1420) with no fragmenting

## What goes wrong

- **No handshake with one peer:** its UDP port is not let through between the two (a firewall), its `Endpoint` is
  wrong, or the keys do not match (each side's `PublicKey` for the other must be the other's `wg pubkey`). WireGuard
  says nothing of a bad key: the packets are dropped silently
- **A handshake once, then none after a quiet while:** the side behind the firewall has no `keepalive`; the
  firewall forgot the flow, and the other side cannot open it again
- **Small pings answer, big ones do not:** the MTU is above the path's
