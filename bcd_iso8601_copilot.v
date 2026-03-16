// =============================================================================
// bcd_iso8601_copilot.v
// 48bit 50us カウンタ -> JST ISO8601 BCD (YYYY MM DD hh mm ss .uuuuuu)
// - counter=0 -> 1970-01-01T09:00:00.000000+09:00
// - days->date conversion uses arithmetic algorithm (no break/while loops)
// =============================================================================
`timescale 1ns/1ps
module bcd_iso8601 (
    input  wire        clk,
    input  wire        rst_n,
    input  wire [47:0] counter,
    output wire [15:0] bcd_year,
    output wire [7:0]  bcd_month,
    output wire [7:0]  bcd_day,
    output wire [7:0]  bcd_hour,
    output wire [7:0]  bcd_min,
    output wire [7:0]  bcd_sec,
    output wire [23:0] bcd_usec
);

// -----------------------------------------------------------------------------
// 1) 50us カウンタ -> unix_sec, remainder count -> usec
// -----------------------------------------------------------------------------
wire [63:0] unix_sec64;
wire [47:0] cnt_rem;
wire [19:0] usec_bin; // 0..999950

assign unix_sec64 = counter / 48'd20000;   // 1秒 = 20000カウント
assign cnt_rem    = counter % 48'd20000;
assign usec_bin   = cnt_rem * 20'd50;      // 50us * cnt_rem -> microseconds

// -----------------------------------------------------------------------------
// 2) JST (+9h)
// -----------------------------------------------------------------------------
wire [63:0] jst_sec64;
assign jst_sec64 = unix_sec64 + 64'd32400; // 9*3600

// -----------------------------------------------------------------------------
// 3) jst_sec -> days, sec_of_day
// -----------------------------------------------------------------------------
wire [63:0] days64;
wire [31:0] sec_of_day;
assign days64      = jst_sec64 / 64'd86400;
assign sec_of_day  = jst_sec64 % 64'd86400;

// -----------------------------------------------------------------------------
// 4) days -> year, month, day (算術変換: civil_from_days)
//    days is days since 1970-01-01
// -----------------------------------------------------------------------------
reg [31:0] days32;
reg signed [31:0] z;
reg signed [31:0] era;
reg signed [31:0] doe;
reg signed [31:0] yoe;
reg signed [31:0] y;
reg signed [31:0] doy;
reg signed [31:0] mp;
reg signed [31:0] m;
reg signed [31:0] d;

always @(*) begin
    // days64 fits into 32 bits for our test ranges; cast safely
    days32 = days64[31:0];

    // 1970-01-01 からの通算日数を暦日（グレゴリオ暦）に変換する
    // Howard Hinnant の civil_from_days を改変したアルゴリズムを使用する
    // 手順: 1970-01-01 からの通算日数を 0000-03-01 からの通算日数に変換する（拡張グレゴリオ暦）
    // オフセット: 0000-03-01 から 1970-01-01 までの日数 = 719468
    z   = $signed(days32) + 32'sd719468;
    era = (z >= 0 ? z : z - 32'sd146096) / 32'sd146097;
    doe = z - era * 32'sd146097;                       // [0, 146096]
    yoe = (doe - doe/32'sd1460 + doe/32'sd36524 - doe/32'sd146096) / 32'sd365; // [0,399]
    y   = yoe + era * 32'sd400;
    doy = doe - (32'sd365 * yoe + yoe/32'sd4 - yoe/32'sd100);
    mp  = (5 * doy + 2) / 32'sd153;
    d   = doy - (32'sd153 * mp + 2) / 32'sd5 + 1;
    m   = mp + (mp < 10 ? 3 : -9);
    y   = y + (m <= 2 ? 1 : 0);

    // assign to unsigned regs (year, month, day)
end

reg [15:0] year_reg;
reg [7:0]  month_reg;
reg [7:0]  day_reg;

always @(*) begin
    // clamp/convert signed y,m,d to unsigned regs
    if (y < 0) year_reg = 16'd0; else year_reg = y[15:0];
    if (m < 1) month_reg = 8'd1; else if (m > 12) month_reg = 8'd12; else month_reg = m[7:0];
    if (d < 1) day_reg = 8'd1; else if (d > 31) day_reg = 8'd31; else day_reg = d[7:0];
end

// -----------------------------------------------------------------------------
// 5) hour/min/sec
// -----------------------------------------------------------------------------
wire [7:0] hour_w = sec_of_day / 32'd3600;
wire [7:0] min_w  = (sec_of_day % 32'd3600) / 32'd60;
wire [7:0] sec_w  = sec_of_day % 32'd60;

// -----------------------------------------------------------------------------
// 6) BCD 変換関数
// -----------------------------------------------------------------------------
function [7:0] to_bcd8;
    input [15:0] val; // 0..99 expected
    reg [7:0] hi;
    reg [7:0] lo;
    begin
        hi = (val / 10) % 10;
        lo = val % 10;
        to_bcd8 = {hi[3:0], lo[3:0]};
    end
endfunction

function [23:0] to_bcd6;
    input [19:0] val; // 0..999999 expected
    reg [3:0] d0,d1,d2,d3,d4,d5;
    reg [19:0] tmp;
    begin
        tmp = val;
        d0 = tmp % 10; tmp = tmp / 10;
        d1 = tmp % 10; tmp = tmp / 10;
        d2 = tmp % 10; tmp = tmp / 10;
        d3 = tmp % 10; tmp = tmp / 10;
        d4 = tmp % 10; tmp = tmp / 10;
        d5 = tmp % 10;
        to_bcd6 = {d5, d4, d3, d2, d1, d0};
    end
endfunction

// -----------------------------------------------------------------------------
// 7) 出力割当
// -----------------------------------------------------------------------------
assign bcd_year  = { to_bcd8(year_reg / 100), to_bcd8(year_reg % 100) };
assign bcd_month = to_bcd8(month_reg);
assign bcd_day   = to_bcd8(day_reg);
assign bcd_hour  = to_bcd8(hour_w);
assign bcd_min   = to_bcd8(min_w);
assign bcd_sec   = to_bcd8(sec_w);
assign bcd_usec  = to_bcd6(usec_bin);

endmodule
