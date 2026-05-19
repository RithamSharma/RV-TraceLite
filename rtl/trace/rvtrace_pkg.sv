`timescale 1ns/1ps
package rvtrace_pkg;
    localparam int PACKET_BITS  = 128;
    localparam int PACKET_BYTES = 16;

    typedef enum logic [2:0] {
        EVENT_SEQUENTIAL    = 3'd0,
        EVENT_BRANCH        = 3'd1,
        EVENT_DIRECT_JUMP   = 3'd2,
        EVENT_INDIRECT_JUMP = 3'd3,
        EVENT_CALL          = 3'd4,
        EVENT_RETURN        = 3'd5,
        EVENT_TRAP          = 3'd6
    } event_kind_t;

    typedef enum logic [7:0] {
        PACKET_SYNC     = 8'h01,
        PACKET_BRANCH   = 8'h02,
        PACKET_JUMP     = 8'h03,
        PACKET_CALL     = 8'h04,
        PACKET_RETURN   = 8'h05,
        PACKET_TRAP     = 8'h06,
        PACKET_OVERFLOW = 8'h07
    } packet_type_t;

    function automatic logic [PACKET_BITS-1:0] make_packet(
        input packet_type_t packet_type,
        input logic [7:0] flags,
        input logic [31:0] source_pc,
        input logic [31:0] target_pc,
        input logic [31:0] metadata
    );
        make_packet = {metadata, target_pc, source_pc, flags, packet_type, 16'h5aa5};
    endfunction
endpackage
