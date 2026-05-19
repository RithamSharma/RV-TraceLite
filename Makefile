.PHONY: env test test-classifier test-encoder test-fifo test-uart test-reset test-visualizer test-python test-core test-e2e test-top test-baseline software software-workloads evaluate bitstream bitstream-baseline bitstreams analyze-vivado program clean

IVERILOG := iverilog
VVP := vvp
SVFLAGS := -g2012 -Wall
BUILD_DIR := build
RISCV_PREFIX ?= riscv64-unknown-elf-
VIVADO ?= vivado
BITSTREAM ?= $(BUILD_DIR)/vivado/rvtrace_lite_urbana.bit
HW_DEVICE ?=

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

test-uart: | $(BUILD_DIR)
	$(IVERILOG) $(SVFLAGS) -s tb_uart_tx -o $(BUILD_DIR)/tb_uart_tx.vvp \
		rtl/uart/uart_tx.sv tb/unit/tb_uart_tx.sv
	$(VVP) $(BUILD_DIR)/tb_uart_tx.vvp

test-reset: | $(BUILD_DIR)
	$(IVERILOG) $(SVFLAGS) -s tb_reset_conditioner -o $(BUILD_DIR)/tb_reset_conditioner.vvp \
		rtl/top/reset_conditioner.sv tb/unit/tb_reset_conditioner.sv
	$(VVP) $(BUILD_DIR)/tb_reset_conditioner.vvp

test-visualizer: | $(BUILD_DIR)
	$(IVERILOG) $(SVFLAGS) -s tb_trace_event_visualizer -o $(BUILD_DIR)/tb_trace_event_visualizer.vvp \
		rtl/trace/rvtrace_pkg.sv rtl/top/trace_event_visualizer.sv \
		tb/unit/tb_trace_event_visualizer.sv
	$(VVP) $(BUILD_DIR)/tb_trace_event_visualizer.vvp

test-python:
	python3 -m unittest discover -s tests -v

software:
	python3 tools/build_demo_image.py

software-workloads:
	python3 tools/build_workloads.py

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

test-e2e: software | $(BUILD_DIR)
	$(IVERILOG) $(SVFLAGS) -DRISCV_FORMAL -s tb_end_to_end_uart \
		-o $(BUILD_DIR)/tb_end_to_end_uart.vvp \
		rtl/trace/rvtrace_pkg.sv rtl/trace/retire_classifier.sv \
		rtl/trace/trace_packet_encoder.sv rtl/fifo/trace_fifo.sv \
		rtl/uart/packet_serializer.sv rtl/uart/uart_tx.sv \
		rtl/adapters/picorv32_rvfi_adapter.sv rtl/core/simple_memory.sv \
		rtl/core/rvtrace_core_system.sv rtl/top/trace_event_visualizer.sv \
		rtl/top/rvtrace_uart_system.sv \
		third_party/picorv32/picorv32.v tb/integration/tb_end_to_end_uart.sv
	$(VVP) $(BUILD_DIR)/tb_end_to_end_uart.vvp
	python3 tools/decode_trace.py $(BUILD_DIR)/sim_trace.hex

test-top: software | $(BUILD_DIR)
	$(IVERILOG) $(SVFLAGS) -DRISCV_FORMAL -s urbana_rvtrace_top \
		-o $(BUILD_DIR)/urbana_rvtrace_top.vvp \
		rtl/trace/rvtrace_pkg.sv rtl/trace/retire_classifier.sv \
		rtl/trace/trace_packet_encoder.sv rtl/fifo/trace_fifo.sv \
		rtl/uart/packet_serializer.sv rtl/uart/uart_tx.sv \
		rtl/adapters/picorv32_rvfi_adapter.sv rtl/core/simple_memory.sv \
		rtl/core/rvtrace_core_system.sv rtl/top/trace_event_visualizer.sv \
		rtl/top/rvtrace_uart_system.sv \
		rtl/top/reset_conditioner.sv rtl/top/urbana_rvtrace_top.sv \
		third_party/picorv32/picorv32.v

test-baseline: software | $(BUILD_DIR)
	$(IVERILOG) $(SVFLAGS) -s urbana_baseline_top -o $(BUILD_DIR)/urbana_baseline_top.vvp \
		rtl/core/simple_memory.sv rtl/top/reset_conditioner.sv \
		rtl/top/urbana_baseline_top.sv third_party/picorv32/picorv32.v

bitstream: software
	@command -v "$(VIVADO)" >/dev/null || { echo "Vivado is required; set VIVADO=/path/to/vivado" >&2; exit 1; }
	"$(VIVADO)" -mode batch -nojournal -nolog -source scripts/run_vivado.tcl

bitstream-baseline: software
	@command -v "$(VIVADO)" >/dev/null || { echo "Vivado is required; set VIVADO=/path/to/vivado" >&2; exit 1; }
	"$(VIVADO)" -mode batch -nojournal -nolog -source scripts/run_vivado_baseline.tcl

bitstreams: bitstream-baseline bitstream
	python3 tools/analyze_vivado_reports.py

analyze-vivado:
	python3 tools/analyze_vivado_reports.py

program:
	@test -f "$(BITSTREAM)" || { echo "Missing bitstream: $(BITSTREAM)" >&2; exit 1; }
	@command -v "$(VIVADO)" >/dev/null || { echo "Vivado is required; set VIVADO=/path/to/vivado" >&2; exit 1; }
	"$(VIVADO)" -mode batch -nojournal -nolog -source scripts/program_urbana.tcl \
		-tclargs "$(BITSTREAM)" "$(HW_DEVICE)"

evaluate: software-workloads
	python3 tools/run_evaluation.py

test: test-classifier test-encoder test-fifo test-uart test-reset test-visualizer test-python test-core test-e2e test-top test-baseline

clean:
	rm -rf build software/build tests/__pycache__ tools/__pycache__ .Xil
	rm -f clockInfo.txt
