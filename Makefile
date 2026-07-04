PRG  = build/neonogram.prg
D64  = build/neonogram.d64
SRC  = $(wildcard src/*.asm)

all: $(D64)

$(PRG): $(SRC)
	@mkdir -p build tmp
	acme src/main.asm

$(D64): $(PRG)
	c1541 -format "neonogram,64" d64 $(D64) >/dev/null
	c1541 -attach $(D64) -write $(PRG) neonogram >/dev/null

run: $(D64)
	x64sc -logfile tmp/vice.log -autostart $(D64)

test: $(D64)
	python3 scripts/drive.py full

clean:
	rm -rf build

.PHONY: all run test clean
