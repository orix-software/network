# ip

## Description

Network configuration, like the `ip` command under Linux. Only `ip route` is available : it
displays the routes.

The CH395 has no routing table. The routes are built from its ip, netmask and gateway, given by the
DHCP : the network must be started before (`netchk`). Routes can't be added or removed.

## Usage

```
ip route [show]
```

## Example

```
default via 192.168.1.1 dev eth0
192.168.1.0/24 dev eth0
```
