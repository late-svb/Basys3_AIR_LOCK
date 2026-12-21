`timescale 1ns / 1ps

module sccb_master #(
    parameter integer CLK_FREQ_HZ  = 100_000_000,
    parameter integer SCCB_FREQ_HZ = 100_000
) (
    input logic       clk,
    input logic       reset,
    input logic       start,
    input logic [7:0] reg_addr,
    input logic [7:0] reg_data,

    output logic scl,
    inout  wire  sda,
    output logic busy,
    output logic done,
    output logic ack_error
);

    // Four FSM phases make one complete SCL period.
    localparam integer DIV_COUNT = CLK_FREQ_HZ / (SCCB_FREQ_HZ * 4);
    localparam integer DIV_WIDTH =
        (DIV_COUNT <= 1) ? 1 : $clog2(DIV_COUNT);
    localparam logic [7:0] DEVICE_WRITE_ADDR = 8'h42;

    typedef enum logic [3:0] {
        IDLE,
        START,
        DEVICE_ADDR,
        ACK1,
        REG_ADDR,
        ACK2,
        REG_DATA,
        ACK3,
        STOP,
        FINISH
    } state_t;

    state_t state;

    logic [7:0] tx_data;
    logic [7:0] reg_addr_buf;
    logic [7:0] reg_data_buf;

    logic [2:0] bit_count;
    logic [1:0] phase;
    logic [DIV_WIDTH-1:0] div_count;

    logic tick;
    logic sda_low;

    assign sda = sda_low ? 1'b0 : 1'bz;

    always_ff @(posedge clk or posedge reset) begin
        if (reset) begin
            div_count <= 0;
            tick      <= 1'b0;
        end else begin
            tick <= 1'b0;

            if (div_count == DIV_COUNT - 1) begin
                div_count <= 0;
                tick      <= 1'b1;
            end else begin
                div_count <= div_count + 1;
            end
        end
    end

    // SCCB FSM
    always_ff @(posedge clk or posedge reset) begin
        if (reset) begin
            state        <= IDLE;
            tx_data      <= 0;
            reg_addr_buf <= 0;
            reg_data_buf <= 0;
            bit_count    <= 0;
            phase        <= 0;

            scl          <= 1'b1;
            sda_low      <= 1'b0;
            busy         <= 1'b0;
            done         <= 1'b0;
            ack_error    <= 1'b0;
        end else begin
            done <= 1'b0;
            if (tick) begin
                case (state)
                    IDLE: begin
                        scl     <= 1'b1;
                        sda_low <= 1'b0;
                        busy    <= 1'b0;
                        phase   <= 0;
                        if (start) begin
                            reg_addr_buf <= reg_addr;
                            reg_data_buf <= reg_data;

                            tx_data      <= DEVICE_WRITE_ADDR;
                            bit_count    <= 3'd7;
                            busy         <= 1'b1;
                            ack_error    <= 1'b0;
                            state        <= START;
                        end
                    end
                    START: begin
                        case (phase)
                            2'd0: begin
                                scl     <= 1'b1;
                                sda_low <= 1'b0;
                                phase   <= 2'd1;
                            end
                            2'd1: begin
                                scl     <= 1'b1;
                                sda_low <= 1'b1;
                                phase   <= 2'd2;
                            end
                            2'd2: begin
                                scl   <= 1'b0;
                                phase <= 2'd3;
                            end
                            2'd3: begin
                                scl       <= 1'b0;
                                phase     <= 0;
                                bit_count <= 3'd7;
                                tx_data   <= DEVICE_WRITE_ADDR;
                                state     <= DEVICE_ADDR;
                            end
                        endcase
                    end
                    DEVICE_ADDR, REG_ADDR, REG_DATA: begin
                        case (phase)
                            2'd0: begin
                                scl     <= 1'b0;
                                sda_low <= ~tx_data[bit_count];
                                phase   <= 2'd1;
                            end
                            2'd1: begin
                                scl   <= 1'b1;
                                phase <= 2'd2;
                            end
                            2'd2: begin

                                scl   <= 1'b1;
                                phase <= 2'd3;
                            end
                            2'd3: begin
                                scl   <= 1'b0;
                                phase <= 0;
                                if (bit_count == 0) begin
                                    bit_count <= 3'd7;
                                    case (state)
                                        DEVICE_ADDR: state <= ACK1;
                                        REG_ADDR:    state <= ACK2;
                                        REG_DATA:    state <= ACK3;
                                        default:     state <= IDLE;
                                    endcase
                                end else begin
                                    bit_count <= bit_count - 1;
                                end
                            end
                        endcase
                    end
                    ACK1, ACK2, ACK3: begin
                        case (phase)
                            2'd0: begin
                                scl     <= 1'b0;
                                sda_low <= 1'b0;
                                phase   <= 2'd1;
                            end
                            2'd1: begin
                                scl   <= 1'b1;
                                phase <= 2'd2;
                            end
                            2'd2: begin
                                scl   <= 1'b1;
                                if (sda !== 1'b0) begin
                                    ack_error <= 1'b1;
                                end
                                phase <= 2'd3;
                            end
                            2'd3: begin
                                scl       <= 1'b0;
                                phase     <= 0;
                                bit_count <= 3'd7;
                                case (state)
                                    ACK1: begin
                                        tx_data <= reg_addr_buf;
                                        state   <= REG_ADDR;
                                    end
                                    ACK2: begin
                                        tx_data <= reg_data_buf;
                                        state   <= REG_DATA;
                                    end
                                    ACK3: begin
                                        state <= STOP;
                                    end
                                    default: begin
                                        state <= IDLE;
                                    end
                                endcase
                            end
                        endcase
                    end
                    STOP: begin
                        case (phase)
                            2'd0: begin
                                scl     <= 1'b0;
                                sda_low <= 1'b1;
                                phase   <= 2'd1;
                            end
                            2'd1: begin
                                scl     <= 1'b1;
                                sda_low <= 1'b1;
                                phase   <= 2'd2;
                            end
                            2'd2: begin

                                scl     <= 1'b1;
                                sda_low <= 1'b0;
                                phase   <= 2'd3;
                            end
                            2'd3: begin
                                scl   <= 1'b1;
                                phase <= 0;
                                state <= FINISH;
                            end
                        endcase
                    end
                    FINISH: begin
                        scl     <= 1'b1;
                        sda_low <= 1'b0;
                        busy    <= 1'b0;
                        done    <= 1'b1;
                        state   <= IDLE;
                    end
                    default: begin
                        state <= IDLE;
                    end
                endcase
            end
        end
    end

endmodule
