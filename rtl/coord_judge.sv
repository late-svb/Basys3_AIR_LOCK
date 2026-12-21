`timescale 1ns / 1ps

module coord_judge (
    input  logic       clk,
    input  logic       rst,
    input  logic [8:0] cx,
    input  logic [7:0] cy,
    input  logic       cvalid,
    input  logic       c_update,
    input  logic       btn_press,
    input  logic       sw,
    output logic [3:0] hover_key,
    output logic       hover_valid,
    output logic [5:0] dwell_cnt,
    output logic       key_press,
    output logic [3:0] key_code,
    output logic       press_src
);

    parameter grid_x0 = 64, grid_y0 = 20, cell_w = 64, cell_h = 50, dwell_frames = 42;

    localparam key_sharp = 4'd10;
    localparam key_star = 4'd11;
    localparam key_none = 4'd15;

    localparam [1:0] idle = 2'd0, dwell = 2'd1, wait_leave = 2'd2;

    logic [1:0] row;
    logic [1:0] col;
    logic [3:0] cell_num;
    logic [3:0] next_key;
    logic in_grid;

    always_ff @(posedge clk or posedge rst) begin
        if (rst) begin
            hover_key   <= key_none;
            hover_valid <= 1'b0;
        end else begin
            if (c_update) begin
                hover_key   <= next_key;
                hover_valid <= in_grid;
            end
        end
    end

    logic [1:0] state;

    always_ff @(posedge clk or posedge rst) begin
        if (rst) begin
            state     <= idle;
            dwell_cnt <= 6'd0;
            key_press <= 1'b0;
            key_code  <= 4'd15;
            press_src <= 1'b0;
        end else begin
            key_press <= 1'b0;
            // 버튼 인가시 가르키던 키값 입력
            if (btn_press && hover_valid) begin
                key_press <= 1'b1;
                key_code <= hover_key;
                press_src <= 1'b1;
                state <= wait_leave;
            end else begin // fsm
                case (state)
                    idle: begin // 기다리는 상태
                        dwell_cnt <= 0;
                        if (hover_valid) begin
                            state <= dwell;
                        end
                        else begin
                            state <= idle;
                        end
                    end
                    dwell: begin // 키패드에서 머무르는 상태
                        if (!hover_valid) begin
                            state <= idle;
                        end else if (c_update) begin
                            if (hover_key == next_key) begin
                                dwell_cnt <= dwell_cnt + 1;
                                if (!sw) begin
                                    dwell_cnt <= 0;
                                end
                                else if (sw && dwell_cnt == dwell_frames - 1) begin
                                    state <= wait_leave;
                                    key_press <= 1'b1;
                                    key_code <= hover_key;
                                    press_src <= 1'b0;
                                end
                            end else begin
                                dwell_cnt <= 0;
                                state <= dwell;
                            end
                        end
                    end
                    wait_leave: begin // 입력 직후 재입력 방지
                        dwell_cnt <= 0;
                        if ((hover_key != next_key) || (!hover_valid)) begin
                            state <= idle;
                        end
                    end
                    default: begin
                        state <= idle;
                    end
                endcase
            end
        end
    end

    always_comb begin
        row = 0;
        col = 0;
        in_grid = 0;
            if (cvalid) begin
                if ((grid_x0 <= cx) && (cx < (grid_x0 + cell_w))) begin
                    col = 0;
                end else if (((grid_x0 + cell_w) <= cx) && (cx < (grid_x0 + 2*cell_w))) begin
                    col = 1;
                end else if (((grid_x0 + 2*cell_w) <= cx) && (cx < (grid_x0 + 3*cell_w))) begin
                    col = 2;
                end
            end
            if (cvalid) begin
                if ((grid_y0 <= cy) && (cy < (grid_y0 + cell_h))) begin
                    row = 0;
                end else if (((grid_y0 + cell_h) <= cy) && (cy < (grid_y0 + 2*cell_h))) begin
                    row = 1;
                end else if (((grid_y0 + 2*cell_h) <= cy) && (cy < (grid_y0 + 3*cell_h))) begin
                    row = 2;
                end else if (((grid_y0 + 3*cell_h) <= cy) && (cy < (grid_y0 + 4*cell_h))) begin
                    row = 3;
                end
            end

        in_grid = (cvalid && (grid_x0 <= cx && cx < grid_x0 + 3*cell_w) && (grid_y0 <= cy && cy < grid_y0 + 4*cell_h)) ? 1 : 0;

        cell_num = (row * 3) + col;

        case (cell_num)
            0:  next_key = 1;
            1:  next_key = 2;
            2:  next_key = 3;
            3:  next_key = 4;
            4:  next_key = 5;
            5:  next_key = 6;
            6:  next_key = 7;
            7:  next_key = 8;
            8:  next_key = 9;
            9:  next_key = key_sharp;
            10: next_key = 0;
            11: next_key = key_star;
            default: begin
                next_key = key_none;
            end
        endcase

        if (!in_grid) next_key = key_none;
    end

endmodule
