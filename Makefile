.PHONY: env test test-classifier test-encoder test-fifo test-python clean

IVERILOG := iverilog
VVP := vvp
SVFLAGS := -g2012 -Wall
BUILD_DIR := build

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

test: test-classifier test-encoder test-fifo test-python

clean:
	rm -f $(BUILD_DIR)/*.vvp
