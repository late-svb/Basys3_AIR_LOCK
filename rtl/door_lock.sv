`timescale 1ns / 1ps

module door_lock (
    input  logic       clk,
    input  logic       rst,
    input  logic       sec_tick,
    input  logic [2:0] sw,
    input  logic       key_press,
    input  logic [3:0] key_code,
    output logic [2:0] lock_state,
    output logic [2:0] digit_cnt,
    output logic [1:0] fail_cnt,
    output logic [4:0] remain_sec,
    output logic       state_chg
);
    logic       digit_push, digit_pop, input_clear, password_save;
    logic       password_match;
    logic       timer_load, timer_en, timer_done;
    logic [4:0] timer_sec;

    door_lock_cu u_cu (
        .clk(clk), .rst(rst), .sw(sw),
        .key_press(key_press), .key_code(key_code),
        .digit_cnt(digit_cnt), .password_match(password_match),
        .timer_done(timer_done),
        .lock_state(lock_state), .fail_cnt(fail_cnt), .state_chg(state_chg),
        .digit_push(digit_push), .digit_pop(digit_pop),
        .input_clear(input_clear), .password_save(password_save),
        .timer_load(timer_load), .timer_en(timer_en), .timer_sec(timer_sec)
    );

    door_lock_dp u_dp (
        .clk(clk), .rst(rst), .key_code(key_code),
        .digit_push(digit_push), .digit_pop(digit_pop),
        .input_clear(input_clear), .password_save(password_save),
        .digit_cnt(digit_cnt), .password_match(password_match)
    );

    door_lock_timer u_timer (
        .clk(clk), .rst(rst), .sec_tick(sec_tick),
        .timer_load(timer_load), .timer_en(timer_en), .timer_sec(timer_sec),
        .remain_sec(remain_sec), .timer_done(timer_done)
    );
endmodule
