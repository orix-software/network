TARGET=network

ca65 -ttelestrat  -DWITH_NETWORK_DEBUG=1 -I dependencies/ch395-lib/src/include/ src/$TARGET.s -o $TARGET.ld65
ld65 -tnone -DWITH_NETWORK_DEBUG=1 $TARGET.ld65 -o $TARGET.rom
cp $TARGET.rom /mnt/s/usr/share/network/

sh docs/builddocs.sh

cp build/usr/share/man/*.hlp /mnt/s/usr/share/man/ -adpR


#cp build/usr/share/man/*.hlp /mnt/s/usr/share/man
