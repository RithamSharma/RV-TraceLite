// HDLC-like framing: 7e delimiters, 7d escape XOR 20, CRC16-CCITT-FALSE.
// CRC and index advance ONLY on acceptance of the entire encoded byte.
module trace_v2_serializer (
    input wire clk, reset, frame_valid,
    output wire frame_ready,
    input wire [183:0] frame_body,
    input wire [4:0] frame_len,
    output wire byte_valid,
    input wire byte_ready,
    output wire [7:0] byte_data,
    output wire active
);
    localparam IDLE=0, START=1, BODY=2, CRC_LO=3, CRC_HI=4, STOP=5;
    reg [2:0] state;
    reg [183:0] data;
    reg [4:0] len, index;
    reg [15:0] crc;
    reg escaped;
    reg [7:0] raw;
    wire escape_needed = raw==8'h7e || raw==8'h7d;
    wire escapeable = state==BODY || state==CRC_LO || state==CRC_HI;
    assign frame_ready = state==IDLE;
    assign active = state!=IDLE;
    assign byte_valid = active;
    assign byte_data = escapeable && escape_needed ?
                       (escaped ? raw ^ 8'h20 : 8'h7d) : raw;
    always @* begin
        case (state)
            BODY: raw=data[7:0];
            CRC_LO: raw=crc[7:0];
            CRC_HI: raw=crc[15:8];
            default: raw=8'h7e;
        endcase
    end
    function automatic [15:0] crc_step(input [15:0] old, input [7:0] b);
        reg [15:0] c;
        integer i;
        begin
            c=old ^ {b,8'b0};
            for(i=0;i<8;i=i+1) c=c[15] ? (c<<1)^16'h1021 : c<<1;
            crc_step=c;
        end
    endfunction
    always @(posedge clk) begin
        if(reset) begin
            state<=IDLE; data<=0; len<=0; index<=0; crc<=16'hffff; escaped<=0;
        end else if(state==IDLE) begin
            if(frame_valid) begin
                data<=frame_body; len<=frame_len; index<=0; crc<=16'hffff; state<=START;
            end
        end else if(byte_ready) begin
            if(escapeable && escape_needed && !escaped) escaped<=1;
            else begin
                escaped<=0;
                case(state)
                    START: state<=BODY;
                    BODY: begin
                        crc<=crc_step(crc,raw); data<=data>>8; index<=index+1;
                        if(index+1==len) state<=CRC_LO;
                    end
                    CRC_LO: state<=CRC_HI;
                    CRC_HI: state<=STOP;
                    STOP: state<=IDLE;
                    default: state<=IDLE;
                endcase
            end
        end
    end
endmodule
