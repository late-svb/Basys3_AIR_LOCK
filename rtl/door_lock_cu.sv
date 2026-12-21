`timescale 1ns / 1ps
module door_lock_cu (
    input  logic       clk,
    input  logic       rst,
    input  logic [2:0] sw,
    input  logic       key_press,
    input  logic [3:0] key_code,
    input  logic [2:0] digit_cnt,
    input  logic       password_match,
    input  logic       timer_done,
    output logic [2:0] lock_state,
    output logic [1:0] fail_cnt,
    output logic       state_chg,
    output logic       digit_push,
    output logic       digit_pop,
    output logic       input_clear,
    output logic       password_save,
    output logic       timer_load,
    output logic       timer_en,
    output logic [4:0] timer_sec
);
    typedef enum logic [2:0] {
        S_INPUT   = 3'd0,
        S_OPEN    = 3'd1,
        S_WRONG   = 3'd2,
        S_LOCKOUT = 3'd3,
        S_ADMIN   = 3'd4
    } state_t;
    state_t state, next_state;

    localparam logic [3:0] KEY_ENTER = 4'hA;
    localparam logic [3:0] KEY_CLEAR = 4'hB;

    // 다음 상태 및 하위 모듈 제어 신호 생성
    always_comb begin
        next_state    = state;
        digit_push    = 1'b0;
        digit_pop     = 1'b0;
        input_clear   = 1'b0;
        password_save = 1'b0;
        timer_load    = 1'b0;
        timer_en      = 1'b0;
        timer_sec     = 5'd0;

        case (state)
            S_INPUT: begin
                if (sw[1]) begin
                    next_state  = S_ADMIN;
                    input_clear = 1'b1;
                end else if (key_press) begin
                    if (key_code <= 4'd9 && digit_cnt < 3'd4)
                        digit_push = 1'b1;
                    else if (key_code == KEY_CLEAR && digit_cnt > 3'd0)
                        digit_pop = 1'b1;
                    else if (key_code == KEY_ENTER && digit_cnt == 3'd4) begin
                        input_clear = 1'b1;
                        timer_load  = 1'b1;
                        if (password_match) begin
                            next_state = S_OPEN;
                            timer_sec  = 5'd5;
                        end else if (fail_cnt == 2'd2) begin
                            next_state = S_LOCKOUT;
                            timer_sec  = 5'd30;
                        end else begin
                            next_state = S_WRONG;
                            timer_sec  = 5'd2;
                        end
                    end
                end
            end
            S_OPEN, S_WRONG, S_LOCKOUT: begin
                timer_en = 1'b1;
                if (timer_done)
                    next_state = S_INPUT;
            end
            S_ADMIN: begin
                if (!sw[1]) begin
                    next_state  = S_INPUT;
                    input_clear = 1'b1;
                end else if (key_press) begin
                    if (key_code <= 4'd9 && digit_cnt < 3'd4)
                        digit_push = 1'b1;
                    else if (key_code == KEY_CLEAR && digit_cnt > 3'd0)
                        digit_pop = 1'b1;
                    else if (key_code == KEY_ENTER && digit_cnt == 3'd4) begin
                        password_save = 1'b1;
                        input_clear   = 1'b1;
                    end
                end
            end
            default: next_state = S_INPUT;
        endcase
    end

    // 상태 및 연속 실패 횟수 저장
    always_ff @(posedge clk or posedge rst) begin
        if (rst) begin
            state      <= S_INPUT;
            lock_state <= S_INPUT;
            fail_cnt   <= 2'd0;
            state_chg  <= 1'b0;
        end else begin
            state      <= next_state;
            lock_state <= next_state;
            state_chg  <= (state != next_state);

            if (state == S_INPUT && timer_load) begin
                if (password_match)
                    fail_cnt <= 2'd0;
                else
                    fail_cnt <= fail_cnt + 1'b1;
            end else if (state == S_LOCKOUT && timer_done) begin
                fail_cnt <= 2'd0;
            end
        end
    end
endmodule
