`timescale 1ns/1ps
// ============================================================================
// tb_coord_judge : 좌표 판단(coord_judge) 단독 검사 (Icarus Verilog / Vivado)
//  - 12개 키: 칸 중앙에 50프레임 머무른 뒤 격자 밖으로 → 키 1회 입력, 키 값 일치
//  - 경계값: x 63/64/255/256, y 69/70/219/220 (시작 이상, 끝 미만)
//  - 연속 입력 방지: 같은 칸에 150프레임 유지해도 1회만 입력
//  - 버튼: 칸 위에서 누르면 즉시 입력, press_src = 1
//  - sw = 0: 머무르기 입력 꺼짐 → 입력 없음
// ============================================================================
module tb_coord_judge;
  logic clk=0, rst=1, cvalid=0, c_update=0, btn=0, sw=1; logic [8:0] cx; logic [7:0] cy;
  logic [3:0] hk, kc; logic hv, kp, src; logic [5:0] dc;
  coord_judge dut(.clk(clk),.rst(rst),.cx(cx),.cy(cy),.cvalid(cvalid),.c_update(c_update),.btn_press(btn),.sw(sw),
    .hover_key(hk),.hover_valid(hv),.dwell_cnt(dc),.key_press(kp),.key_code(kc),.press_src(src));
  always #5 clk=~clk;
  int presses=0, fail=0, r, c, p0; logic [3:0] last;
  always @(posedge clk) if (kp) begin presses++; last=kc; end
  task frame(input int x, input int y, input bit v); begin cx=x; cy=y; cvalid=v; @(posedge clk); c_update<=1; @(posedge clk); c_update<=0; repeat(3) @(posedge clk); end endtask
  task hold(input int x,y,n); repeat(n) frame(x,y,1); endtask
  int exp[12]; initial begin exp[0]=1;exp[1]=2;exp[2]=3;exp[3]=4;exp[4]=5;exp[5]=6;exp[6]=7;exp[7]=8;exp[8]=9;exp[9]=10;exp[10]=0;exp[11]=11; end
  initial begin
    repeat(3) @(posedge clk); rst=0;
    for (int k=0;k<12;k++) begin r=k/3; c=k%3; p0=presses;
      hold(64+c*64+32, 20+r*50+25, 50); frame(0,0,0); frame(0,0,0);
      if (presses!=p0+1 || last!=exp[k]) begin fail++; $display("FAIL key %0d presses+%0d code %0d", k, presses-p0, last); end
    end
    // boundary: x=63 out, x=64 in, x=255 in, x=256 out ; y=219 in, 220 out
    frame(63,30,1); if (hv) begin fail++; $display("FAIL x63"); end
    frame(64,30,1); if (!hv || hk!=1) begin fail++; $display("FAIL x64"); end
    frame(255,30,1); if (hk!=3) begin fail++; $display("FAIL x255"); end
    frame(256,30,1); if (hv) begin fail++; $display("FAIL x256"); end
    frame(100,219,1); if (hk!=10) begin fail++; $display("FAIL y219 %0d",hk); end
    frame(100,220,1); if (hv) begin fail++; $display("FAIL y220"); end
    frame(100,69,1); if (hk!=1) begin fail++; $display("FAIL y69"); end
    frame(100,70,1); if (hk!=4) begin fail++; $display("FAIL y70"); end
    // long hold -> only one press
    frame(0,0,0); begin p0=presses; hold(150,95,150); if (presses!=p0+1) begin fail++; $display("FAIL repeat %0d",presses-p0); end end
    // button press immediate
    frame(0,0,0); begin p0=presses; frame(220,195,1); btn<=1; @(posedge clk); btn<=0; repeat(2) @(posedge clk);
      if (presses!=p0+1 || last!=11 || !src) begin fail++; $display("FAIL btn"); end end
    // sw=0 -> no dwell input
    frame(0,0,0); sw=0; begin p0=presses; hold(100,45,60); if (presses!=p0) begin fail++; $display("FAIL sw0"); end end
    $display("key_press count = %0d, FAIL = %0d", presses, fail); $finish;
  end
endmodule
