TARGET=network

ca65.exe -ttelestrat -I dependencies/ch395-lib/src/include/ src/$TARGET.s -o $TARGET.ld65  
ld65.exe -tnone  $TARGET.ld65 -o $TARGET.rom 
cp $TARGET.rom /s/usr/share/network/
