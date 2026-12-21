`timescale 1ns / 1ps

module ov7670_sccb #(
    parameter integer CLK_FREQ_HZ    = 100_000_000,
    parameter integer SCCB_FREQ_HZ   = 100_000,
    parameter integer PWR_WAIT_CYCLES = 1_000_000,
    parameter integer RST_WAIT_CYCLES = 500_000
) (
    input  logic       clk,
    input  logic       reset,

    output logic       scl,
    inout  wire        sda,

    output logic       init_done,
    output logic       ack_error,
    output logic [6:0] init_index
);

    logic       start;
    logic [7:0] reg_addr;
    logic [7:0] reg_data;
    logic       busy;
    logic       done;

    ov7670_init #(
        .PWR_WAIT_CYCLES(PWR_WAIT_CYCLES),
        .RST_WAIT_CYCLES(RST_WAIT_CYCLES)
    ) u_init (
        .clk       (clk),
        .reset     (reset),
        .start     (start),
        .reg_addr  (reg_addr),
        .reg_data  (reg_data),
        .busy      (busy),
        .done      (done),
        .init_done (init_done),
        .init_index(init_index)
    );

    sccb_master #(
        .CLK_FREQ_HZ (CLK_FREQ_HZ),
        .SCCB_FREQ_HZ(SCCB_FREQ_HZ)
    ) u_sccb_master (
        .clk      (clk),
        .reset    (reset),
        .start    (start),
        .reg_addr (reg_addr),
        .reg_data (reg_data),
        .scl      (scl),
        .sda      (sda),
        .busy     (busy),
        .done     (done),
        .ack_error(ack_error)
    );

endmodule
