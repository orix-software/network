# netchk

## Description

Starts the network : CH395 stack, cable, then DHCP. Displays the ip when the network is started.

This command is launched by the kernel when Orix boots, before the shell : it is the first command
of the bank, and the bank has the autostart token (`"AS"` in `$FFF1-$FFF2`, see `docs/autostart.md`
in the kernel). The kernel must support the autostart of the RAM banks (see `network.md`).

It can be launched again by hand, for example after plugging the cable.

The network bank must be started before the bank which launches `/etc/autoboot` (systemd), if the
scripts use the network. The kernel starts the RAM banks first, then the ROM banks.

Then it asks the modem connected with the USB / RS232 cable, if there is one : this is ppp0 (see
`ifcfg.md`). It reads its configuration, and leaves its transparent mode if needed : `at
at+out_trans=0` starts this mode again.

## Usage

```
netchk
```

## Messages

| Message | Timeout |
|---|---|
| `Starting Networking ...` : the CH395 is found, always displayed before the other checks | |
| `Network: started, ip a.b.c.d` | |
| `Network: chip not found` : no CH395 | |
| `Network: stack error n` : the stack does not start, n is the status of the CH395 (16 : busy) | 1 s |
| `Network: cable disconnected` : also if the cable was unplugged after the start of the network | 3 s |
| `Network: no answer from the chip` : the CH395 was found, but it does not answer any more | 1 s |
| `..., reset` after one of these two messages : the CH395 is reset, see below | 1 s |
| `Network: bad mac address, use setmac` : see below | |
| `Network: no answer from dhcp` | 10 s |
| `Network: ppp0 up, ip a.b.c.d` | |
| `Network: ppp0, no answer` : there is a cable, but the modem does not answer. See `ifcfg ppp0 up` | 3 s |

## Reset of the CH395

At boot, the kernel only initializes the stack of the CH395 (`CH395_INIT`). When the Oric is reset
without being switched off, the CH395 keeps its state.

If the stack does not start, or if the CH395 does not answer any more, `netchk` resets it
(`CH395_RESET_ALL`), initializes it and tries again, only once. If the message is displayed a second
time without `, reset`, switch the Oric off and on.

## Invalid mac address

The mac address is stored in the EEPROM of the CH395. If it is lost (`ff:ff:ff:ff:ff:ff` or
`00:00:00:00:00:00`, displayed by `ifcfg`), the cable is detected but the switches drop the frames :
the DHCP can't answer.

It can be written again with `setmac` (see `setmac.md`), for example with a local address :

```
setmac 02:4f:52:49:43:02
```