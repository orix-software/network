# dig

## Description

Finds the IPv4 address of a host name (DNS, record A). If the name is an alias, the canonical name is
displayed too (`IN CNAME`). The TTL is not displayed.

## Usage

```
dig [-i eth0|ppp0] host
```

Without `-i`, `dig` uses `eth0`, or else `ppp0` if the network is not started on `eth0`.

The name has 42 characters at most.

Returns 0 if the name is found, or else 1 : in a bash script, `if dig www.oric.org; then`.

## Example

```
/#dig www.oric.org
;; ANSWER SECTION:
www.oric.org.  IN CNAME oric.org.
oric.org.  IN A 213.186.33.19
;; SERVER: 192.168.1.1 (ppp0)
```

`(ppp0)` is displayed when the answer comes from the modem.

## DNS server

* `eth0` : the one given by the DHCP, or else 8.8.8.8.
* `ppp0` : the HLK-RM04 does not give the one it received with the DHCP. `dig` asks its gateway, which
  is usually the DNS server of the network, then 8.8.8.8 if there is no answer. Without DHCP, it is the
  DNS of its configuration (`at+net_dns`).

## With ppp0

The HLK-RM04 has no command to resolve a name. `dig` sets it for a moment as an UDP client of the DNS
server (`mode`, `remotepro`, `remoteip`, `remoteport`), sends the query in transparent mode, then
restores the four settings. It takes about 6 seconds, or 10 if the first server does not answer.

* The settings are never saved in the module (no `at+net_commit`).
* A connection of the module with another computer is cut during `dig`.
* Don't stop the Oric during `dig` : the settings would not be restored. Switch the module off and on
  to find the saved ones again.

## Errors

`dig: can not resolve host (error n)` :

| Error | Meaning |
|---|---|
| 1 | The name does not exist |
| 2 | No answer from the DNS server, try again |
| 3 | Wrong name, or wrong answer |
| 4 | The name exists, but has no IPv4 address |
| 5 | Out of memory |
| 50, 65 | The network is not started (`netchk`) |
| 60 | No answer (`eth0`) |
| 252 | No answer from the modem (`ppp0`) |

| Message | Meaning |
|---|---|
| `dig: ppp0 is not up` | No modem found at boot : use `ifcfg ppp0 up` |
| `dig: the settings of the modem are not restored` | The modem does not answer any more : switch it off and on |
