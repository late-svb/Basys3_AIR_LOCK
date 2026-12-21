`timescale 1ns / 1ps

module door_lock_dp (
    input  logic       clk,
    input  logic       rst,
    input  logic [3:0] key_code,
    input  logic       digit_push,
    input  logic       digit_pop,
    input  logic       input_clear,
    input  logic       password_save,
    output logic [2:0] digit_cnt,
    output logic       password_match
);
    localparam logic [15:0] DEFAULT_PASSWORD = 16'h1234;
    logic [15:0] password;
    logic [15:0] input_password;

    assign password_match = (input_password == password);

    always_ff @(posedge clk or posedge rst) begin
        if (rst) begin
            password       <= DEFAULT_PASSWORD;
            input_password <= 16'h0000;
            digit_cnt      <= 3'd0;
        end else begin
            // 비밀번호 저장과 입력 초기화는 같은 클럭에 가능
            if (password_save)
                password <= input_password;

            if (input_clear) begin
                input_password <= 16'h0000;
                digit_cnt      <= 3'd0;
            end else if (digit_push && digit_cnt < 3'd4) begin
                input_password <= {input_password[11:0], key_code};
                digit_cnt      <= digit_cnt + 1'b1;
            end else if (digit_pop && digit_cnt > 3'd0) begin
                input_password <= {4'h0, input_password[15:4]};
                digit_cnt      <= digit_cnt - 1'b1;
            end
        end
    end
endmodule
