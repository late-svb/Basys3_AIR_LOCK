`timescale 1ns / 1ps

module ov7670_init #(
    parameter integer PWR_WAIT_CYCLES = 1_000_000,
    parameter integer RST_WAIT_CYCLES = 500_000
) (
    input logic clk,
    input logic reset,

    output logic       start,
    output logic [7:0] reg_addr,
    output logic [7:0] reg_data,
    input  logic       busy,
    input  logic       done,

    output logic       init_done,
    output logic [6:0] init_index
);

    localparam integer REG_COUNT = 77;
    localparam integer MAX_WAIT_CYCLES =
        (PWR_WAIT_CYCLES > RST_WAIT_CYCLES) ?
        PWR_WAIT_CYCLES : RST_WAIT_CYCLES;
    localparam integer WAIT_CNT_WIDTH = (MAX_WAIT_CYCLES <= 1) ? 1 : $clog2(
        MAX_WAIT_CYCLES
    );

    typedef enum logic [2:0] {
        PWR_WAIT,
        SEND,
        WAIT_DONE,
        RST_WAIT,
        NEXT_REG,
        FINISH
    } state_t;

    state_t state;
    logic [WAIT_CNT_WIDTH-1:0] wait_cnt;

    ov7670_reg_table u_reg_table (
        .index   (init_index),
        .reg_addr(reg_addr),
        .reg_data(reg_data)
    );

    always_ff @(posedge clk or posedge reset) begin
        if (reset) begin
            state      <= PWR_WAIT;
            wait_cnt   <= '0;
            start      <= 1'b0;
            init_done  <= 1'b0;
            init_index <= 7'd0;
        end else begin
            case (state)
                PWR_WAIT: begin
                    start <= 1'b0;
                    if ((PWR_WAIT_CYCLES <= 1) ||
                        (wait_cnt == PWR_WAIT_CYCLES - 1)) begin
                        wait_cnt <= '0;
                        state    <= SEND;
                    end else begin
                        wait_cnt <= wait_cnt + 1'b1;
                    end
                end

                SEND: begin
                    start <= 1'b1;
                    if (busy) begin
                        start <= 1'b0;
                        state <= WAIT_DONE;
                    end
                end

                // SEND: begin
                //     if (!busy) begin
                //         start <= 1'b1;
                //         state <= WAIT_DONE;
                //     end
                // end

                WAIT_DONE: begin
                    start <= 1'b0;
                    if (done) begin
                        if (init_index == 7'd0) begin
                            wait_cnt <= '0;
                            state    <= RST_WAIT;
                        end else begin
                            state <= NEXT_REG;
                        end
                    end
                end

                RST_WAIT: begin
                    start <= 1'b0;
                    if ((RST_WAIT_CYCLES <= 1) ||
                        (wait_cnt == RST_WAIT_CYCLES - 1)) begin
                        wait_cnt <= '0;
                        state    <= NEXT_REG;
                    end else begin
                        wait_cnt <= wait_cnt + 1'b1;
                    end
                end

                NEXT_REG: begin
                    start <= 1'b0;
                    if (init_index == REG_COUNT - 1) begin
                        init_done <= 1'b1;
                        state     <= FINISH;
                    end else begin
                        init_index <= init_index + 1'b1;
                        state      <= SEND;
                    end
                end

                FINISH: begin
                    start     <= 1'b0;
                    init_done <= 1'b1;
                end

                default: begin
                    start <= 1'b0;
                    state <= PWR_WAIT;
                end
            endcase
        end
    end

endmodule
