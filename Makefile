ASM = nasm
ASMFLAGS = -f elf64 -g -F dwarf
LD = ld

TARGET = mini-redis
SOURCES = $(wildcard src/*.asm)
OBJECTS = $(patsubst src/%.asm,build/%.o,$(SOURCES))

.PHONY: all clean run debug

all: $(TARGET)

$(TARGET): $(OBJECTS)
	$(LD) -e _start -o $@ $^

build:
	mkdir -p build

build/%.o: src/%.asm | build
	$(ASM) $(ASMFLAGS) -o $@ $<

run: $(TARGET)
	./$(TARGET)

debug: $(TARGET)
	gdb ./$(TARGET)

clean:
	rm -rf build $(TARGET)