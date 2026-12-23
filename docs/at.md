# at

## Description

Sends a command to the modem connected with a USB / RS232 cable, and displays the answer. The command
is sent as it is written, with its quotes.

Written for the HLK-RM04 (Hi-Link). It also works with the modems which end their answers with `OK` or
`ERROR`.

The bank `usbcore` must be loaded (it manages the USB port), with a kernel which has the services
(`docs/services.md` in the kernel). The cable must have a PL2303 chip.

## Usage

```
at [-e] [-b speed] [command]
```

* `command` : `at+ver=?` (version of the HLK-RM04) if there is no command
* `-b` : speed (8 bits, no parity, 1 stop bit). By default, the speed of ppp0 : 9600 bauds, or the
  one given to `ifcfg ppp0 up`
* `-e` : leaves the transparent mode of the HLK-RM04 before the command, see below

Ctrl+C stops.

## Examples

```
at
at at+netmode=?
at at+remoteip=192.168.1.10
at -b 115200 AT+GMR
```

## Transparent mode

When its connection works, the HLK-RM04 sends everything it receives to the network, and does not
answer to the commands. There are two ways to come back to the commands :

* the pin ES/RST of the module, set to low for a short time (the factory values are restored if it is
  too long) ;
* `at -e`, only if `at+escape=1` was sent to the module before : `+++`, 500 ms, then 3 ESC.

`at at+out_trans=0` starts the transparent mode again.

## End of the answer

`ok`, `error` or `fail`. The HLK-RM04 sends nothing after the value of a question (`=?`) : the command
stops 1 second after the value. The other commands wait 25 seconds at most, because
`at+net_commit=1` is slow.

## Errors

| Message | Meaning |
|---|---|
| `at: bank usbcore not found` | `usbcore` is not loaded, or the kernel has no services |
| `at: no USB device` | Nothing on the USB port |
| `at: not a PL2303 cable: xxxx:xxxx` | Another USB device is connected |
| `at: no answer` | Wrong speed, transparent mode, or RX and TX not crossed |
| `at: USB error xx` | Error of the USB port (`usb_service.inc`) |

While a file is read or written on the USB key or the SD card, the cable can't be used : the same chip
manages both.
