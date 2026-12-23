# setmac

## Description

Displays or changes the mac address of the network card (CH395).

The address is stored in the EEPROM of the CH395 : it is kept when the Oric is switched off. It is
written by the manufacturer of the chip, don't change it if it is valid. If it is lost
(`ff:ff:ff:ff:ff:ff`), the cable is detected but the switches drop the frames : `netchk` displays
`Network: bad mac address, use setmac`.

## Usage

```
setmac
setmac xx:xx:xx:xx:xx:xx
```

Without argument, displays the current address. With an address, displays the current one and the
new one, and asks a confirmation (`y`) before writing. Then switch the Oric off and on.

## Example

```
setmac 02:4f:52:49:43:02
```

## Choice of the address

* An address which starts with `02` is a local address : it can be chosen freely.
* It must be different for each device of the same network.
* The first byte must be even (odd : multicast), and the address can't be `00:00:00:00:00:00`.
