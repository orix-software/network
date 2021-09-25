TARGET=network

ca65.exe -ttelestrat  -DWITH_NETWORK_DEBUG=1 -I dependencies/ch395-lib/src/include/ src/$TARGET.s -o $TARGET.ld65  
ld65.exe -tnone -DWITH_NETWORK_DEBUG=1 $TARGET.ld65 -o $TARGET.rom 
cp $TARGET.rom /s/usr/share/network/
