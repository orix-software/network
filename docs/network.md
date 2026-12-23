# Network rom

## Configure Dns server

Use resvctl

## The bank must be in RAM

The bank keeps the state of `ppp0` (the modem connected with the USB / RS232 cable, see `ifcfg.md`) in
its own memory : `rambank = "True"` in `bpm.tml` links it with `ram.cfg`, which has a `BSS` segment.

In a ROM bank, all the commands work, except `ifcfg ppp0 up`, and `ppp0` is never displayed.

Any RAM bank can be used, except 33 and 35 (shortcuts of bash), 52 (kernel) and the one of `usbcore`.
For example the bank 63, with `usbcore` in the bank 64 :

    orixcfg -b 63 -l network.rom

In Oricutron (`plugins/twilighte.cfg`) :

    twilbankram31='roms/network'
    twilbankram32='roms/usbcore'

* Remove the bank network from the ROM banks : a ROM bank is searched before the RAM banks, so the
  old commands would be used, and the network would be started twice.
* The bank must already be loaded when Orix boots, to be started by the kernel.
* The other banks can't read this memory : the exchanges with `usbcore` use a small malloc, freed at
  the end of the command.
