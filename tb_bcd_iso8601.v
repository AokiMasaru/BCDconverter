// =============================================================================
// テストベンチ: bcd_iso8601  (マイクロ秒出力検証)
// =============================================================================
`timescale 1ns/1ps
module tb_bcd_iso8601;
    reg clk, rst_n;
    reg [47:0] counter;
    wire [15:0] bcd_year;
    wire [7:0]  bcd_month, bcd_day, bcd_hour, bcd_min, bcd_sec;
    wire [23:0] bcd_usec;

    bcd_iso8601 uut(.clk(clk),.rst_n(rst_n),.counter(counter),
        .bcd_year(bcd_year),.bcd_month(bcd_month),.bcd_day(bcd_day),
        .bcd_hour(bcd_hour),.bcd_min(bcd_min),.bcd_sec(bcd_sec),
        .bcd_usec(bcd_usec));

    always #5 clk=~clk;
    integer pass_cnt, fail_cnt;

    task check;
        input [47:0]  cnt;
        input [15:0]  ey;
        input [7:0]   emo, ed, eh, emi, es;
        input [23:0]  eus;
        input [8*40-1:0] label;
        begin
            counter = cnt;
            @(posedge clk); #1;
            if (bcd_year==ey && bcd_month==emo && bcd_day==ed &&
                bcd_hour==eh && bcd_min==emi && bcd_sec==es && bcd_usec==eus) begin
                $display("PASS [%0s]  %04h-%02h-%02hT%02h:%02h:%02h.%06h+09:00",
                    label,bcd_year,bcd_month,bcd_day,bcd_hour,bcd_min,bcd_sec,bcd_usec);
                pass_cnt=pass_cnt+1;
            end else begin
                $display("FAIL [%0s]", label);
                $display("  GOT: %04h-%02h-%02hT%02h:%02h:%02h.%06h+09:00",
                    bcd_year,bcd_month,bcd_day,bcd_hour,bcd_min,bcd_sec,bcd_usec);
                $display("  EXP: %04h-%02h-%02hT%02h:%02h:%02h.%06h+09:00",
                    ey,emo,ed,eh,emi,es,eus);
                fail_cnt=fail_cnt+1;
            end
        end
    endtask

    initial begin
        clk=0; rst_n=0; counter=0; pass_cnt=0; fail_cnt=0;
        #20; rst_n=1;
        $display("=== BCD ISO8601 テストベンチ (マイクロ秒対応) ===");
        $display("counter=0 => 1970-01-01T09:00:00.000000+09:00");
        $display("");
        check(48'd0, 16'h1970, 8'h01, 8'h01, 8'h09, 8'h00, 8'h00, 24'h000000, "counter=0 (epoch, 0us)");
        check(48'd1, 16'h1970, 8'h01, 8'h01, 8'h09, 8'h00, 8'h00, 24'h000050, "counter=1 (+50us)");
        check(48'd2, 16'h1970, 8'h01, 8'h01, 8'h09, 8'h00, 8'h00, 24'h000100, "counter=2 (+100us)");
        check(48'd19999, 16'h1970, 8'h01, 8'h01, 8'h09, 8'h00, 8'h00, 24'h999950, "counter=19999 (+999950us)");
        check(48'd20000, 16'h1970, 8'h01, 8'h01, 8'h09, 8'h00, 8'h01, 24'h000000, "+1sec (0us)");
        check(48'd22469, 16'h1970, 8'h01, 8'h01, 8'h09, 8'h00, 8'h01, 24'h123450, "+1sec+123450us");
        check(48'd35139816002469, 16'h2025, 8'h09, 8'h04, 8'h22, 8'h00, 8'h00, 24'h123450, "old+123450us");
        check(48'd281474976710655, 16'h2415, 8'h12, 8'h24, 8'h23, 8'h40, 8'h35, 24'h532750, "max48");
        check(48'd35473804957655 , 16'h2026, 8'h03, 8'h17, 8'h04, 8'h44, 8'h07, 24'h882750, "Now");
        $display("");
        $display("=== 結果: %0d PASS, %0d FAIL ===", pass_cnt, fail_cnt);
        if (fail_cnt==0) $display("全テスト合格");
        else             $display("*** テスト失敗あり ***");
        $finish;
    end
endmodule