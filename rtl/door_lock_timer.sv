`timescale 1ns / 1ps

module door_lock_timer (
    input  logic       clk,
    input  logic       rst,
    input  logic       sec_tick,
    input  logic       timer_load,
    input  logic       timer_en,
    input  logic [4:0] timer_sec,
    output logic [4:0] remain_sec,
    output logic       timer_done
);
    // 마지막 1초의 sec_tick에서 FSM에 종료를 알린다.
    assign timer_done = timer_en && sec_tick &&
                        (remain_sec == 5'd1);

    always_ff @(posedge clk or posedge rst) begin
        if (rst) begin
            remain_sec <= 5'd0;
        end else if (timer_load) begin
            // OPEN: 5, WRONG: 2, LOCKOUT: 30
            remain_sec <= timer_sec;
        end else if (timer_en && sec_tick) begin
            if (remain_sec > 5'd0)
                remain_sec <= remain_sec - 1'b1;
        end
    end
endmodule
