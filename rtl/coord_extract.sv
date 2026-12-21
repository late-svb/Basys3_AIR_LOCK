`timescale 1ns / 1ps

module coord_extract (
    input  logic        clk,
    input  logic        reset,
    input  logic [ 9:0] x_pixel,
    input  logic [ 9:0] y_pixel,
    input  logic        de,
    input  logic [15:0] cam_rgb,     // RGB565
    input  logic        frame_tick,
    output logic [ 8:0] cx,
    output logic [ 7:0] cy,
    output logic        cvalid,
    output logic        c_update,
    output logic        is_red
);
    logic [15:0] rgb_d;
    logic [9:0] x_d, y_d;
    logic de_d;

    always_ff @(posedge clk or posedge reset) begin
        if (reset) begin
            rgb_d <= 0;
            x_d   <= 0;
            y_d   <= 0;
            de_d  <= 0;
        end else begin
            rgb_d <= cam_rgb;
            x_d   <= x_pixel;
            y_d   <= y_pixel;
            de_d  <= de;
        end
    end

    logic [4:0] r, b;
    logic [5:0] g;

    assign {r, g, b} = rgb_d;

    logic cam_area;

    assign cam_area = de_d && (x_d < 320) && (y_d < 240);

    // v1: 단순 임계 (R 높고 G·B 낮음)
    // assign is_red = cam_area && (r > 16) && (g[5:1] < 10) && (b < 10);

    // v2: 차이 기반 (R이 G·B보다 일정 이상 큼)
    // assign is_red = cam_area && (r > 12) && (r > g[5:1] + 8) && (r > b + 8);

    // v3: 비율 기반 (R이 G·B의 1.5배 초과, 2R > 3G)
    assign is_red = cam_area && (r > 8) && ({r, 1'b0} > 3 * g[5:1]) && ({r, 1'b0} > 3 * b);

    logic [26:0] sum_x, sum_y;  // 27비트
    logic [26:0] div_sum_x, div_sum_y;
    logic [26:0] quot_x, quot_y;
    logic [18:0] count, div_count;  // 19비트

    logic div_done;
    logic x_done, y_done;
    logic div_start;

    divider x_divider (
        .clk     (clk),
        .reset   (reset),
        .start   (div_start),
        .dividend(div_sum_x),
        .divisor (div_count),
        .quotient(quot_x),
        .done    (x_done)
    );

    divider y_divider (
        .clk     (clk),
        .reset   (reset),
        .start   (div_start),
        .dividend(div_sum_y),
        .divisor (div_count),
        .quotient(quot_y),
        .done    (y_done)
    );

    assign div_done = x_done && y_done;

    always_ff @(posedge clk or posedge reset) begin
        if (reset) begin
            sum_x     <= 0;
            sum_y     <= 0;
            count     <= 0;
            cx        <= 0;
            cy        <= 0;
            cvalid    <= 0;
            c_update  <= 0;
            div_start <= 0;
            div_sum_x <= 0;
            div_sum_y <= 0;
            div_count <= 0;
        end else begin
            c_update  <= 1'b0;
            div_start <= 1'b0;
            if (frame_tick) begin
                div_sum_x <= sum_x;
                div_sum_y <= sum_y;
                div_count <= count;
                div_start <= 1'b1;
                sum_x <= 0;  // 다음 프레임 준비
                sum_y <= 0;
                count <= 0;
            end else if (div_done) begin
                cx       <= quot_x;
                cy       <= quot_y;
                cvalid   <= (div_count >= 80);  // 20픽셀 × 4클럭
                c_update <= 1'b1;
            end else if (is_red) begin
                sum_x <= sum_x + x_d;
                sum_y <= sum_y + y_d;
                count <= count + 1;
            end
        end
    end

endmodule

module divider (
    input  logic        clk,
    input  logic        reset,
    input  logic        start,
    input  logic [26:0] dividend,  // 나눠지는 수
    input  logic [18:0] divisor,   // 나누는 수
    output logic [26:0] quotient,  // 몫
    output logic        done
);

    logic        busy;
    logic [ 4:0] cnt;
    logic [18:0] rem;
    logic [19:0] rem_next;

    assign rem_next = {rem, quotient[26]};  // 한 비트 내리기

    always_ff @(posedge clk or posedge reset) begin
        if (reset) begin
            busy     <= 0;
            cnt      <= 0;
            rem      <= 0;
            quotient <= 0;
            done     <= 0;
        end else begin
            done <= 1'b0;
            if (start) begin
                busy     <= 1'b1;
                cnt      <= 0;
                rem      <= 0;
                quotient <= dividend;
            end else if (busy) begin
                if (rem_next >= divisor) begin
                    rem      <= rem_next - divisor;
                    quotient <= {quotient[25:0], 1'b1};
                end else begin
                    rem      <= rem_next;
                    quotient <= {quotient[25:0], 1'b0};
                end
                cnt <= cnt + 1;
                if (cnt == 26) begin
                    busy <= 1'b0;
                    done <= 1'b1;
                end
            end
        end
    end
endmodule
