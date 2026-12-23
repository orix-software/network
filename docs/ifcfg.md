# ifcfg

## Description

Displays the network interfaces, like `ifconfig` under Linux.

* `eth0` : the CH395. Link status (PHY), mac address, ip address, netmask, gateway and DNS servers
  (DNS 2 only if it is set). The values are read in the chip : ip, netmask, gateway and DNS are the
  ones given by the DHCP, the network must be started before (`netchk`).
* `ppp0` : the modem (HLK-RM04) connected with the USB / RS232 cable. It is displayed if the cable was
  found. The values were read at boot, or by the last `ifcfg ppp0 up`, and are kept in the bank :
  `ifcfg` does not use the USB port.

The ip of `ppp0` is the one that the modem received (`at+net_wanip`), or else the one of its
configuration (`at+net_ip`). The DNS are displayed only in the second case : the modem does not give
the ones received with the DHCP.

## Usage

```
ifcfg
ifcfg ppp0 up [speed]
```

`ifcfg ppp0 up` asks the modem again, for example when it was not ready at boot, or after a change of
its configuration with `at`. If it does not answer, it tries to leave the transparent mode (see
`at.md`). `speed` (9600 by default) is kept, and `at` uses it too.

`dig` can use `ppp0` (see `dig.md`). `ping` only uses `eth0` : the HLK-RM04 has no command for it.

## Example

```
eth0: link up 100M full
  ether 84:c2:e4:01:02:03
  inet  192.168.1.10
  mask  255.255.255.0
  gw    192.168.1.1
  dns   192.168.1.1
ppp0: up, modem V1.95(May  9 2014)
  ether 40:D6:3C:01:02:03
  ether 40:D6:3C:01:02:02
  inet  192.168.1.57
  mask  255.255.255.0
  gw    192.168.1.1
```

## Errors

| Message | Meaning |
|---|---|
| `ifcfg: no network card (CH395)` | No CH395, and no ppp0 |
| `ppp0: no answer from the modem` | Not powered, still starting, wrong speed, or transparent mode |
| `ppp0: bank usbcore not found` | `usbcore` is not loaded, or the kernel has no services |
| `ppp0: no USB device` | Nothing on the USB port |
| `ppp0: not a PL2303 cable` | Another USB device is connected |
| `ppp0: the bank network must be in RAM` | The bank is in ROM : it can't keep the state of ppp0 |
