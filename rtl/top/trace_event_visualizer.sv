`timescale 1ns/1ps
module trace_event_visualizer #(
    parameter int unsigned DEPTH = 16,
    parameter int unsigned SHOW_CYCLES = 30_000_000,
    parameter int unsigned GAP_CYCLES = 10_000_000,
    localparam int unsigned PTR_WIDTH = (DEPTH <= 2) ? 1 : $clog2(DEPTH),
    localparam int unsigned COUNT_WIDTH = $clog2(DEPTH + 1),
    localparam int unsigned TIMER_MAX = (SHOW_CYCLES > GAP_CYCLES) ? SHOW_CYCLES : GAP_CYCLES,
    localparam int unsigned TIMER_WIDTH = (TIMER_MAX <= 2) ? 1 : $clog2(TIMER_MAX)
) (
    input  logic                       clk,
    input  logic                       reset,
    input  logic                       event_valid,
    input  rvtrace_pkg::event_kind_t   event_kind,
    output logic [3:0]                 leds,
    output logic                       replay_active,
    output logic                       overflow_sticky
);
    import rvtrace_pkg::*;

    typedef enum logic [1:0] {IDLE, SHOW, GAP} replay_state_t;
    replay_state_t state;
    event_kind_t memory [0:DEPTH-1];
    logic [PTR_WIDTH-1:0] write_pointer, read_pointer;
    logic [COUNT_WIDTH-1:0] count;
    logic [TIMER_WIDTH-1:0] timer;
    logic capture_event, push_event, pop_event;

    function automatic logic [3:0] event_pattern(input event_kind_t kind);
        case (kind)
            EVENT_BRANCH:                      event_pattern = 4'b0001;
            EVENT_DIRECT_JUMP,
            EVENT_INDIRECT_JUMP:                event_pattern = 4'b0010;
            EVENT_CALL:                         event_pattern = 4'b0100;
            EVENT_RETURN:                       event_pattern = 4'b1000;
            EVENT_TRAP:                         event_pattern = 4'b1111;
            default:                            event_pattern = 4'b0000;
        endcase
    endfunction

    assign capture_event = event_valid && (event_kind != EVENT_SEQUENTIAL);
    assign push_event = capture_event && (count < DEPTH);
    assign pop_event = (state == IDLE) && (count != 0);
    assign replay_active = (state != IDLE) || (count != 0);

    always_ff @(posedge clk) begin
        if (reset) begin
            state           <= IDLE;
            write_pointer   <= '0;
            read_pointer    <= '0;
            count           <= '0;
            timer           <= '0;
            leds            <= 4'b0000;
            overflow_sticky <= 1'b0;
        end else begin
            if (push_event) begin
                memory[write_pointer] <= event_kind;
                write_pointer <= (write_pointer == DEPTH-1) ? '0 : write_pointer + 1'b1;
            end else if (capture_event) begin
                overflow_sticky <= 1'b1;
            end

            if (pop_event)
                read_pointer <= (read_pointer == DEPTH-1) ? '0 : read_pointer + 1'b1;

            case ({push_event, pop_event})
                2'b10: count <= count + 1'b1;
                2'b01: count <= count - 1'b1;
                default: count <= count;
            endcase

            case (state)
                IDLE: begin
                    leds  <= 4'b0000;
                    timer <= '0;
                    if (pop_event) begin
                        leds  <= event_pattern(memory[read_pointer]);
                        state <= SHOW;
                    end
                end
                SHOW: begin
                    if (timer == SHOW_CYCLES - 1) begin
                        leds  <= 4'b0000;
                        timer <= '0;
                        state <= GAP;
                    end else begin
                        timer <= timer + 1'b1;
                    end
                end
                GAP: begin
                    if (timer == GAP_CYCLES - 1) begin
                        timer <= '0;
                        state <= IDLE;
                    end else begin
                        timer <= timer + 1'b1;
                    end
                end
                default: state <= IDLE;
            endcase
        end
    end

    initial begin
        if (DEPTH < 2 || SHOW_CYCLES < 1 || GAP_CYCLES < 1)
            $error("trace_event_visualizer parameters are out of range");
    end
endmodule
