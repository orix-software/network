TARGET=network

ca65 -ttelestrat  -DWITH_NETWORK_DEBUG=1 -I libs/usr/include/asm/ src/$TARGET.s -o $TARGET.ld65
ld65 -tnone -DWITH_NETWORK_DEBUG=1 $TARGET.ld65 libs/lib8/ch395-8.lib -o $TARGET.rom
#cp $TARGET.rom /mnt/s/usr/share/network/

sh docs/builddocs.sh

cp build/usr/share/man/*.hlp /mnt/s/usr/share/man/ -adpR


#cp build/usr/share/man/*.hlp /mnt/s/usr/share/man
