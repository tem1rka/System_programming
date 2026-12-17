.PHONY: all clean
all: server client series

server: server.o
	gcc -no-pie -Wl,-z,noexecstack server.o -o server

client: client.o
	gcc -no-pie -Wl,-z,noexecstack client.o -o client

series: series.o
	gcc -no-pie -Wl,-z,noexecstack series.o -lm -o series

%.o: %.asm
	fasm $< $@

clean:
	rm -f server.o client.o series.o server client series
