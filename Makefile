.PHONY: env test test-classifier test-encoder test-fifo test-python test-core software clean

IVERILOG := iverilog
VVP := vvp
SVFLAGS := -g2012 -Wall
BUILD_DIR := build
RISCV_PREFIX ?= riscv64-unknown-elf-

env:
	@bash scripts/check_environment.sh

$(BUILD_DIR):
	@mkdir -p $(BUILD_DIR)

test-classifier: | $(BUILD_DIR)
	$(IVERILOG) $(SVFLAGS) -s tb_retire_classifier -o $(BUILD_DIR)/tb_retire_classifier.vvp \
		rtl/trace/rvtrace_pkg.sv rtl/trace/retire_classifier.sv tb/unit/tb_retire_classifier.sv
	$(VVP) $(BUILD_DIR)/tb_retire_classifier.vvp

test-encoder: | $(BUILD_DIR)
	$(IVERILOG) $(SVFLAGS) -s tb_trace_packet_encoder -o $(BUILD_DIR)/tb_trace_packet_encoder.vvp \
		rtl/trace/rvtrace_pkg.sv rtl/trace/trace_packet_encoder.sv tb/unit/tb_trace_packet_encoder.sv
	$(VVP) $(BUILD_DIR)/tb_trace_packet_encoder.vvp

test-fifo: | $(BUILD_DIR)
	$(IVERILOG) $(SVFLAGS) -s tb_trace_fifo -o $(BUILD_DIR)/tb_trace_fifo.vvp \
		rtl/fifo/trace_fifo.sv tb/unit/tb_trace_fifo.sv
	$(VVP) $(BUILD_DIR)/tb_trace_fifo.vvp

test-python:
	python3 -m unittest discover -s tests -v

software:
	python3 tools/build_demo_image.py

software-gnu:
	@mkdir -p software/build
	$(RISCV_PREFIX)gcc -march=rv32i -mabi=ilp32 -nostdlib -nostartfiles \
		-Wl,-T,software/linker/rvtrace.ld -Wl,-Map,software/build/trace_demo.map \
		-o software/build/trace_demo.elf software/tests/trace_demo.S
	$(RISCV_PREFIX)objdump -d software/build/trace_demo.elf > software/build/trace_demo.lst
	$(RISCV_PREFIX)objcopy -O binary software/build/trace_demo.elf software/build/trace_demo.bin
	python3 tools/bin_to_word_hex.py software/build/trace_demo.bin software/build/trace_demo.hex

test-core: software | $(BUILD_DIR)
	$(IVERILOG) $(SVFLAGS) -DRISCV_FORMAL -s tb_picorv32_retirement \
		-o $(BUILD_DIR)/tb_picorv32_retirement.vvp \
		rtl/trace/rvtrace_pkg.sv rtl/trace/retire_classifier.sv \
		rtl/adapters/picorv32_rvfi_adapter.sv rtl/core/simple_memory.sv \
		rtl/core/rvtrace_core_system.sv third_party/picorv32/picorv32.v \
		tb/integration/tb_picorv32_retirement.sv
	$(VVP) $(BUILD_DIR)/tb_picorv32_retirement.vvp

test: test-classifier test-encoder test-fifo test-python test-core

clean:
	rm -f $(BUILD_DIR)/*.vvp
