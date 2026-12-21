`timescale 1ns / 1ps

// ============================================================================
// uart_gui (UART top)
//  - uart_packet : K / S / G / P 패킷을 만들어 바이트 단위로 넘김
//  - uart_tx     : 바이트를 115200 8N1 직렬 비트로 tx 핀에 내보냄
// ============================================================================
module uart_gui (
    input  logic       clk, rst, frame_tick,
    input  logic [3:0] sw,
    input  logic [8:0] cx,
    input  logic [7:0] cy,
    input  logic       cvalid,
    input  logic [3:0] hover_key, key_code,
    input  logic       hover_valid, key_press, press_src,
    input  logic [5:0] dwell_cnt,
    input  logic [2:0] lock_state, digit_cnt,
    input  logic [1:0] fail_cnt,
    input  logic [4:0] remain_sec,
    input  logic       state_chg,
    output logic       tx              // UART TX 핀 (USB-UART, A18)
);
    logic       tx_start, tx_busy;
    logic [7:0] tx_data;

    uart_packet u_uart_packet (
        .clk        (clk),
        .rst        (rst),
        .frame_tick (frame_tick),
        .sw         (sw),
        .cx         (cx),
        .cy         (cy),
        .cvalid     (cvalid),
        .hover_key  (hover_key),
        .key_code   (key_code),
        .hover_valid(hover_valid),
        .key_press  (key_press),
        .press_src  (press_src),
        .dwell_cnt  (dwell_cnt),
        .lock_state (lock_state),
        .digit_cnt  (digit_cnt),
        .fail_cnt   (fail_cnt),
        .remain_sec (remain_sec),
        .state_chg  (state_chg),
        .tx_busy    (tx_busy),
        .tx_start   (tx_start),
        .tx_data    (tx_data)
    );

    uart_tx #(
        .CLK_FREQ_HZ(100_000_000),
        .BAUD       (115_200)
    ) u_uart_tx (
        .clk     (clk),
        .rst     (rst),
        .tx_start(tx_start),
        .tx_data (tx_data),
        .tx_busy (tx_busy),
        .tx      (tx)
    );
endmodule

module uart_packet(
    input logic clk, rst, frame_tick,
    input logic [3:0] sw,
    input logic [8:0] cx,
    input logic [7:0] cy,
    input logic cvalid,
    input logic [3:0] hover_key, key_code,
    input logic hover_valid, key_press, press_src,
    input logic [5:0] dwell_cnt,
    input logic [2:0] lock_state, digit_cnt,
    input logic [1:0] fail_cnt,
    input logic [4:0] remain_sec,
    input logic state_chg, tx_busy,
    output logic tx_start,
    output logic [7:0] tx_data
);
    function automatic [7:0] hexchar(input [3:0] n);
        hexchar = n<10 ? 8'h30+n : 8'h41+n-10;
    endfunction
    function automatic [7:0] keychar(input [3:0] n);
        case(n)
            10: keychar="#"; 11: keychar="*"; 15: keychar="-";
            default: keychar=hexchar(n);
        endcase
    endfunction
    function automatic [7:0] statechar(input [2:0] n);
        case(n)
            0: statechar="I"; 1: statechar="O"; 2: statechar="W";
            3: statechar="L"; 4: statechar="A"; default: statechar="?";
        endcase
    endfunction
    function automatic [15:0] dec2(input [5:0] n);
        dec2={hexchar(n/10),hexchar(n%10)};
    endfunction
    wire [23:0] x_ascii={hexchar({3'b0,cx[8]}),hexchar(cx[7:4]),hexchar(cx[3:0])};
    wire [23:0] y_ascii={8'h30,hexchar(cy[7:4]),hexchar(cy[3:0])};
    wire [63:0] k_msg={"$K,",keychar(key_code),",",(press_src?8'h42:8'h44),16'h0D0A};
    wire [63:0] s_msg={"$S,",statechar(lock_state),",",hexchar({2'b0,fail_cnt}),16'h0D0A};
    wire [111:0] p_msg={"$P,",x_ascii,",",y_ascii,",",hexchar({3'b0,cvalid}),16'h0D0A};
    wire [255:0] g_msg={"$G,",statechar(lock_state),",",hexchar({1'b0,digit_cnt}),",",hexchar({2'b0,fail_cnt}),",",dec2({1'b0,remain_sec}),",",keychar(hover_valid?hover_key:4'hF),",",hexchar({3'b0,hover_valid}),",",dec2(dwell_cnt),",",x_ascii,",",y_ascii,",",hexchar({3'b0,cvalid}),",",(sw[0]?8'h44:8'h42),16'h0D0A};
    logic [63:0] k_buf,s_buf;
    logic [255:0] g_buf, packet;
    logic kp,sp,gp;
    logic [1:0] gc;
    logic [3:0] pc;
    logic [5:0] left;
    typedef enum logic [1:0] {IDLE,SEND,WAIT_BUSY,WAIT_DONE} state_t;
    state_t state;
    always_ff @(posedge clk or posedge rst) begin
        if(rst) begin
            state<=IDLE; kp<=0; sp<=0; gp<=0; gc<=0; pc<=0;
            k_buf<=0; s_buf<=0; g_buf<=0; packet<=0; left<=0; tx_start<=0; tx_data<=0;
        end else begin
            tx_start<=0;
            case(state)
                IDLE: if(!tx_busy) begin
                    if(kp) begin packet<={k_buf,192'b0}; left<=8; kp<=0; state<=SEND; end
                    else if(sp && !key_press) begin packet<={s_buf,192'b0}; left<=8; sp<=0; state<=SEND; end
                    else if(gp && !key_press && !state_chg && !(frame_tick && gc==2)) begin packet<=g_buf; left<=32; gp<=0; state<=SEND; end
                    else if(!key_press && !state_chg && frame_tick && pc==9 && sw[3] && gc!=2) begin packet<={p_msg,144'b0}; left<=14; state<=SEND; end
                end
                SEND: if(!tx_busy) begin tx_data<=packet[255:248]; tx_start<=1; state<=WAIT_BUSY; end
                WAIT_BUSY: if(tx_busy) state<=WAIT_DONE;
                WAIT_DONE: if(!tx_busy) begin
                    packet<=packet<<8; left<=left-1;
                    if(left==1) state<=IDLE; else state<=SEND;
                end
            endcase
            if(key_press) begin kp<=1; k_buf<=k_msg; end
            if(state_chg) begin sp<=1; s_buf<=s_msg; end
            if(frame_tick) begin
                if(gc==2) begin gc<=0; gp<=1; g_buf<=g_msg; end else gc<=gc+1;
                if(pc==9) pc<=0; else pc<=pc+1;
            end
        end
    end

endmodule

// ============================================================================
// UART 송신기 (115200 8N1, LSB 먼저, 대기 High)
//  - tx_start를 받은 다음 클럭부터 tx_busy=1 → 10비트 전송 후 tx_busy=0
// ============================================================================
module uart_tx #(
    parameter int CLK_FREQ_HZ = 100_000_000,
    parameter int BAUD        = 115_200
) (
    input  logic       clk,
    input  logic       rst,
    input  logic       tx_start,
    input  logic [7:0] tx_data,
    output logic       tx_busy,
    output logic       tx
);
    localparam int BIT_CYCLES = CLK_FREQ_HZ / BAUD;   // 868

    logic [$clog2(BIT_CYCLES)-1:0] baud_cnt;
    logic [3:0]                    bit_idx;            // 0: start, 1~8: data, 9: stop
    logic [9:0]                    shift;              // {stop, data[7:0], start}

    always_ff @(posedge clk or posedge rst) begin
        if (rst) begin
            tx_busy  <= 1'b0;
            tx       <= 1'b1;
            baud_cnt <= '0;
            bit_idx  <= '0;
            shift    <= '1;
        end else if (!tx_busy) begin
            tx <= 1'b1;
            if (tx_start) begin
                tx_busy  <= 1'b1;
                shift    <= {1'b1, tx_data, 1'b0};
                bit_idx  <= '0;
                baud_cnt <= '0;
            end
        end else begin
            tx <= shift[bit_idx];
            if (baud_cnt == $bits(baud_cnt)'(BIT_CYCLES - 1)) begin
                baud_cnt <= '0;
                if (bit_idx == 4'd9) tx_busy <= 1'b0;
                else                 bit_idx <= bit_idx + 1'b1;
            end else begin
                baud_cnt <= baud_cnt + 1'b1;
            end
        end
    end
endmodule
