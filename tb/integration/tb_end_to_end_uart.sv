`timescale 1ns/1ps
module tb_end_to_end_uart;
    localparam int CLOCKS_PER_BIT=10;
    logic clk=0, reset=1;
    logic uart_tx_out, core_trap, trace_overflow, trace_activity, transport_idle;
    logic [3:0] visualizer_leds;
    logic visualizer_active, visualizer_overflow;
    logic result_valid;
    logic [31:0] result_value, retired_count, control_flow_count, emitted_packet_count;
    logic [15:0] fifo_high_watermark;
    integer output_file;
    int rx_counter, rx_bit_index, packet_byte_index, packet_count;
    int sync_count, branch_count, jump_count, call_count, return_count, trap_count, overflow_count;
    logic [1:0] rx_state;
    logic [7:0] rx_byte;
    logic [127:0] rx_packet;
    int cycles;

    always #5 clk=~clk;
    rvtrace_uart_system #(
        .CLOCK_FREQUENCY(1000), .BAUD_RATE(100), .FIFO_DEPTH(32), .SYNC_INTERVAL(256)
    ) dut (.*);

    always @(posedge clk) begin
        if (reset) begin
            rx_state=0; rx_counter=0; rx_bit_index=0; rx_byte=0;
            packet_byte_index=0; packet_count=0;
            sync_count=0; branch_count=0; jump_count=0; call_count=0;
            return_count=0; trap_count=0; overflow_count=0; rx_packet=0;
        end else begin
            case (rx_state)
                0: if (!uart_tx_out) begin
                    rx_counter=CLOCKS_PER_BIT + CLOCKS_PER_BIT/2 - 1;
                    rx_bit_index=0; rx_byte=0; rx_state=1;
                end
                1: if (rx_counter == 0) begin
                    rx_byte[rx_bit_index]=uart_tx_out;
                    rx_counter=CLOCKS_PER_BIT-1;
                    if (rx_bit_index == 7) rx_state=2; else rx_bit_index=rx_bit_index+1;
                end else rx_counter=rx_counter-1;
                2: if (rx_counter == 0) begin
                    if (!uart_tx_out) $fatal(1, "UART stop bit low");
                    rx_packet[packet_byte_index*8 +: 8]=rx_byte;
                    $fwrite(output_file, "%02x", rx_byte);
                    if (packet_byte_index == 15) begin
                        $fwrite(output_file, "\n");
                        packet_count=packet_count+1;
                        if (rx_packet[15:0] !== 16'h5aa5) $fatal(1, "bad packet magic");
                        case (rx_packet[23:16])
                            1: sync_count=sync_count+1;
                            2: branch_count=branch_count+1;
                            3: jump_count=jump_count+1;
                            4: call_count=call_count+1;
                            5: return_count=return_count+1;
                            6: trap_count=trap_count+1;
                            7: overflow_count=overflow_count+1;
                            default: $fatal(1, "bad packet type %h", rx_packet[23:16]);
                        endcase
                        packet_byte_index=0;
                    end else packet_byte_index=packet_byte_index+1;
                    rx_state=0;
                end else rx_counter=rx_counter-1;
            endcase
        end
    end

    initial begin
        output_file=$fopen("build/sim_trace.hex", "w");
        if (!output_file) $fatal(1, "cannot open build/sim_trace.hex");
        repeat(5) @(posedge clk);
        @(negedge clk); reset=0;
        for (cycles=0; cycles<30000; cycles++) begin
            @(posedge clk); #1;
            if (core_trap && transport_idle && packet_count == emitted_packet_count) begin
                $fclose(output_file);
                if (trace_overflow || overflow_count || visualizer_overflow)
                    $fatal(1, "unexpected trace or visualizer overflow");
                if (retired_count != 24 || control_flow_count != 9)
                    $fatal(1, "statistics retired=%0d control=%0d", retired_count, control_flow_count);
                if (packet_count != 10 || sync_count != 1 || branch_count != 3 ||
                    jump_count != 1 || call_count != 2 || return_count != 2 || trap_count != 1)
                    $fatal(1, "packet counts total=%0d sync=%0d branch=%0d jump=%0d call=%0d return=%0d trap=%0d",
                           packet_count,sync_count,branch_count,jump_count,call_count,return_count,trap_count);
                $display("PASS tb_end_to_end_uart packets=%0d bytes=%0d high_watermark=%0d",
                         packet_count, packet_count*16, fifo_high_watermark);
                $finish;
            end
        end
        $fatal(1, "timeout draining UART packets=%0d emitted=%0d", packet_count, emitted_packet_count);
    end
endmodule
