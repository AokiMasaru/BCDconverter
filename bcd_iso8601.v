// =============================================================================
// BCD ISO8601 タイムスタンプ エンコーダ  (UNIXエポック基準・うるう年完全対応)
//
// 入力  : 48ビットカウンタ（50 µs ごとにインクリメント）
// 出力  : ISO8601形式 BCDエンコード タイムスタンプ（タイムゾーン固定: +09:00 JST）
//
// counter = 0  =>  UNIXエポック  1970-01-01T00:00:00Z
//                              = 1970-01-01T09:00:00+09:00
//
// カウンタ容量:
//   2^48 - 1 = 281,474,976,710,655 ticks
//   @ 50 µs/tick  =>  14,073,748,835 秒  ~  162,890 日  ~  445 年
//   カバー範囲    :  1970-01-01T09:00:00+09:00
//                 ~  2415-12-24T23:40:35+09:00
//
// うるう年規則 (グレゴリオ暦):
//   (year%4==0) かつ NOT (year%100==0 かつ year%400!=0) の場合にうるう年
//   例: 1972年=うるう年、2100年=平年、2400年=うるう年
//
// BCD出力形式 (各ニブル = 10進数1桁):
//   bcd_year [15:0] = {千の位, 百の位, 十の位, 一の位}
//   bcd_month [ 7:0] = {十の位, 一の位}
//   bcd_day   [ 7:0] = {十の位, 一の位}
//   bcd_hour  [ 7:0] = {十の位, 一の位}   (JST = UTC+9)
//   bcd_min   [ 7:0] = {十の位, 一の位}
//   bcd_sec   [ 7:0] = {十の位, 一の位}
// =============================================================================

module bcd_iso8601 (
    input  wire        clk,
    input  wire        rst_n,
    input  wire [47:0] counter,      // 50 µs tickカウンタ (0 = UNIXエポック)
    output reg  [15:0] bcd_year,     // BCD 4桁 年 (1970..2415)
    output reg  [ 7:0] bcd_month,    // BCD 2桁 月 (01..12)
    output reg  [ 7:0] bcd_day,      // BCD 2桁 日 (01..31)
    output reg  [ 7:0] bcd_hour,     // BCD 2桁 時 (00..23) JST=UTC+9
    output reg  [ 7:0] bcd_min,      // BCD 2桁 分 (00..59)
    output reg  [ 7:0] bcd_sec,      // BCD 2桁 秒 (00..59)
    output reg  [23:0] bcd_usec     // BCD 6桁 マイクロ秒 (000000..999950)
);

    // =========================================================================
    // [1]  Tick数  ->  UNIXタイムスタンプ (1970-01-01T00:00:00Z からの秒数)
    // =========================================================================
    // 50 µs/tick  =>  20,000 ticks/秒
    localparam [31:0] TICKS_PER_SEC = 32'd20_000;

    wire [47:0] unix_ts  = counter / TICKS_PER_SEC;
    wire [14:0] tick_rem  = counter % TICKS_PER_SEC;  // 秒内余りtick (0..19999)
    wire [19:0] usec_w    = {5'b0, tick_rem} * 20'd50; // マイクロ秒 (0..999950)

    // =========================================================================
    // [2]  JSTオフセット加算 (+09:00 = +32400 秒) → 日付と時刻に分解
    // =========================================================================
    localparam [47:0] JST_OFFSET = 48'd32_400;   // 9 * 3600

    wire [47:0] jst_ts       = unix_ts + JST_OFFSET;
    wire [47:0] abs_day_w    = jst_ts / 32'd86400;
    wire [16:0] sec_in_day_w = jst_ts % 32'd86400;

    wire [7:0] hour_w = sec_in_day_w[16:0] / 17'd3600;
    wire [7:0] min_w  = (sec_in_day_w[16:0] % 17'd3600) / 17'd60;
    wire [7:0] sec_w  = sec_in_day_w[16:0] % 17'd60;

    // =========================================================================
    // [3]  年ROMテーブル  (インデックス 0=1970年 .. 445=2415年、446エントリ)
    //      year_start_day(i) : 1970-01-01 から 1970+i 年の1月1日までの累積日数
    //      is_leap_year(i)   : 1970+i 年がうるう年なら 1
    // =========================================================================

    function [17:0] year_start_day;
        input [8:0] idx;   // 0=1970 .. 445=2415
        begin
            case (idx)
                9'd0: year_start_day = 18'd0; // 1970
                9'd1: year_start_day = 18'd365; // 1971
                9'd2: year_start_day = 18'd730; // 1972
                9'd3: year_start_day = 18'd1096; // 1973
                9'd4: year_start_day = 18'd1461; // 1974
                9'd5: year_start_day = 18'd1826; // 1975
                9'd6: year_start_day = 18'd2191; // 1976
                9'd7: year_start_day = 18'd2557; // 1977
                9'd8: year_start_day = 18'd2922; // 1978
                9'd9: year_start_day = 18'd3287; // 1979
                9'd10: year_start_day = 18'd3652; // 1980
                9'd11: year_start_day = 18'd4018; // 1981
                9'd12: year_start_day = 18'd4383; // 1982
                9'd13: year_start_day = 18'd4748; // 1983
                9'd14: year_start_day = 18'd5113; // 1984
                9'd15: year_start_day = 18'd5479; // 1985
                9'd16: year_start_day = 18'd5844; // 1986
                9'd17: year_start_day = 18'd6209; // 1987
                9'd18: year_start_day = 18'd6574; // 1988
                9'd19: year_start_day = 18'd6940; // 1989
                9'd20: year_start_day = 18'd7305; // 1990
                9'd21: year_start_day = 18'd7670; // 1991
                9'd22: year_start_day = 18'd8035; // 1992
                9'd23: year_start_day = 18'd8401; // 1993
                9'd24: year_start_day = 18'd8766; // 1994
                9'd25: year_start_day = 18'd9131; // 1995
                9'd26: year_start_day = 18'd9496; // 1996
                9'd27: year_start_day = 18'd9862; // 1997
                9'd28: year_start_day = 18'd10227; // 1998
                9'd29: year_start_day = 18'd10592; // 1999
                9'd30: year_start_day = 18'd10957; // 2000
                9'd31: year_start_day = 18'd11323; // 2001
                9'd32: year_start_day = 18'd11688; // 2002
                9'd33: year_start_day = 18'd12053; // 2003
                9'd34: year_start_day = 18'd12418; // 2004
                9'd35: year_start_day = 18'd12784; // 2005
                9'd36: year_start_day = 18'd13149; // 2006
                9'd37: year_start_day = 18'd13514; // 2007
                9'd38: year_start_day = 18'd13879; // 2008
                9'd39: year_start_day = 18'd14245; // 2009
                9'd40: year_start_day = 18'd14610; // 2010
                9'd41: year_start_day = 18'd14975; // 2011
                9'd42: year_start_day = 18'd15340; // 2012
                9'd43: year_start_day = 18'd15706; // 2013
                9'd44: year_start_day = 18'd16071; // 2014
                9'd45: year_start_day = 18'd16436; // 2015
                9'd46: year_start_day = 18'd16801; // 2016
                9'd47: year_start_day = 18'd17167; // 2017
                9'd48: year_start_day = 18'd17532; // 2018
                9'd49: year_start_day = 18'd17897; // 2019
                9'd50: year_start_day = 18'd18262; // 2020
                9'd51: year_start_day = 18'd18628; // 2021
                9'd52: year_start_day = 18'd18993; // 2022
                9'd53: year_start_day = 18'd19358; // 2023
                9'd54: year_start_day = 18'd19723; // 2024
                9'd55: year_start_day = 18'd20089; // 2025
                9'd56: year_start_day = 18'd20454; // 2026
                9'd57: year_start_day = 18'd20819; // 2027
                9'd58: year_start_day = 18'd21184; // 2028
                9'd59: year_start_day = 18'd21550; // 2029
                9'd60: year_start_day = 18'd21915; // 2030
                9'd61: year_start_day = 18'd22280; // 2031
                9'd62: year_start_day = 18'd22645; // 2032
                9'd63: year_start_day = 18'd23011; // 2033
                9'd64: year_start_day = 18'd23376; // 2034
                9'd65: year_start_day = 18'd23741; // 2035
                9'd66: year_start_day = 18'd24106; // 2036
                9'd67: year_start_day = 18'd24472; // 2037
                9'd68: year_start_day = 18'd24837; // 2038
                9'd69: year_start_day = 18'd25202; // 2039
                9'd70: year_start_day = 18'd25567; // 2040
                9'd71: year_start_day = 18'd25933; // 2041
                9'd72: year_start_day = 18'd26298; // 2042
                9'd73: year_start_day = 18'd26663; // 2043
                9'd74: year_start_day = 18'd27028; // 2044
                9'd75: year_start_day = 18'd27394; // 2045
                9'd76: year_start_day = 18'd27759; // 2046
                9'd77: year_start_day = 18'd28124; // 2047
                9'd78: year_start_day = 18'd28489; // 2048
                9'd79: year_start_day = 18'd28855; // 2049
                9'd80: year_start_day = 18'd29220; // 2050
                9'd81: year_start_day = 18'd29585; // 2051
                9'd82: year_start_day = 18'd29950; // 2052
                9'd83: year_start_day = 18'd30316; // 2053
                9'd84: year_start_day = 18'd30681; // 2054
                9'd85: year_start_day = 18'd31046; // 2055
                9'd86: year_start_day = 18'd31411; // 2056
                9'd87: year_start_day = 18'd31777; // 2057
                9'd88: year_start_day = 18'd32142; // 2058
                9'd89: year_start_day = 18'd32507; // 2059
                9'd90: year_start_day = 18'd32872; // 2060
                9'd91: year_start_day = 18'd33238; // 2061
                9'd92: year_start_day = 18'd33603; // 2062
                9'd93: year_start_day = 18'd33968; // 2063
                9'd94: year_start_day = 18'd34333; // 2064
                9'd95: year_start_day = 18'd34699; // 2065
                9'd96: year_start_day = 18'd35064; // 2066
                9'd97: year_start_day = 18'd35429; // 2067
                9'd98: year_start_day = 18'd35794; // 2068
                9'd99: year_start_day = 18'd36160; // 2069
                9'd100: year_start_day = 18'd36525; // 2070
                9'd101: year_start_day = 18'd36890; // 2071
                9'd102: year_start_day = 18'd37255; // 2072
                9'd103: year_start_day = 18'd37621; // 2073
                9'd104: year_start_day = 18'd37986; // 2074
                9'd105: year_start_day = 18'd38351; // 2075
                9'd106: year_start_day = 18'd38716; // 2076
                9'd107: year_start_day = 18'd39082; // 2077
                9'd108: year_start_day = 18'd39447; // 2078
                9'd109: year_start_day = 18'd39812; // 2079
                9'd110: year_start_day = 18'd40177; // 2080
                9'd111: year_start_day = 18'd40543; // 2081
                9'd112: year_start_day = 18'd40908; // 2082
                9'd113: year_start_day = 18'd41273; // 2083
                9'd114: year_start_day = 18'd41638; // 2084
                9'd115: year_start_day = 18'd42004; // 2085
                9'd116: year_start_day = 18'd42369; // 2086
                9'd117: year_start_day = 18'd42734; // 2087
                9'd118: year_start_day = 18'd43099; // 2088
                9'd119: year_start_day = 18'd43465; // 2089
                9'd120: year_start_day = 18'd43830; // 2090
                9'd121: year_start_day = 18'd44195; // 2091
                9'd122: year_start_day = 18'd44560; // 2092
                9'd123: year_start_day = 18'd44926; // 2093
                9'd124: year_start_day = 18'd45291; // 2094
                9'd125: year_start_day = 18'd45656; // 2095
                9'd126: year_start_day = 18'd46021; // 2096
                9'd127: year_start_day = 18'd46387; // 2097
                9'd128: year_start_day = 18'd46752; // 2098
                9'd129: year_start_day = 18'd47117; // 2099
                9'd130: year_start_day = 18'd47482; // 2100
                9'd131: year_start_day = 18'd47847; // 2101
                9'd132: year_start_day = 18'd48212; // 2102
                9'd133: year_start_day = 18'd48577; // 2103
                9'd134: year_start_day = 18'd48942; // 2104
                9'd135: year_start_day = 18'd49308; // 2105
                9'd136: year_start_day = 18'd49673; // 2106
                9'd137: year_start_day = 18'd50038; // 2107
                9'd138: year_start_day = 18'd50403; // 2108
                9'd139: year_start_day = 18'd50769; // 2109
                9'd140: year_start_day = 18'd51134; // 2110
                9'd141: year_start_day = 18'd51499; // 2111
                9'd142: year_start_day = 18'd51864; // 2112
                9'd143: year_start_day = 18'd52230; // 2113
                9'd144: year_start_day = 18'd52595; // 2114
                9'd145: year_start_day = 18'd52960; // 2115
                9'd146: year_start_day = 18'd53325; // 2116
                9'd147: year_start_day = 18'd53691; // 2117
                9'd148: year_start_day = 18'd54056; // 2118
                9'd149: year_start_day = 18'd54421; // 2119
                9'd150: year_start_day = 18'd54786; // 2120
                9'd151: year_start_day = 18'd55152; // 2121
                9'd152: year_start_day = 18'd55517; // 2122
                9'd153: year_start_day = 18'd55882; // 2123
                9'd154: year_start_day = 18'd56247; // 2124
                9'd155: year_start_day = 18'd56613; // 2125
                9'd156: year_start_day = 18'd56978; // 2126
                9'd157: year_start_day = 18'd57343; // 2127
                9'd158: year_start_day = 18'd57708; // 2128
                9'd159: year_start_day = 18'd58074; // 2129
                9'd160: year_start_day = 18'd58439; // 2130
                9'd161: year_start_day = 18'd58804; // 2131
                9'd162: year_start_day = 18'd59169; // 2132
                9'd163: year_start_day = 18'd59535; // 2133
                9'd164: year_start_day = 18'd59900; // 2134
                9'd165: year_start_day = 18'd60265; // 2135
                9'd166: year_start_day = 18'd60630; // 2136
                9'd167: year_start_day = 18'd60996; // 2137
                9'd168: year_start_day = 18'd61361; // 2138
                9'd169: year_start_day = 18'd61726; // 2139
                9'd170: year_start_day = 18'd62091; // 2140
                9'd171: year_start_day = 18'd62457; // 2141
                9'd172: year_start_day = 18'd62822; // 2142
                9'd173: year_start_day = 18'd63187; // 2143
                9'd174: year_start_day = 18'd63552; // 2144
                9'd175: year_start_day = 18'd63918; // 2145
                9'd176: year_start_day = 18'd64283; // 2146
                9'd177: year_start_day = 18'd64648; // 2147
                9'd178: year_start_day = 18'd65013; // 2148
                9'd179: year_start_day = 18'd65379; // 2149
                9'd180: year_start_day = 18'd65744; // 2150
                9'd181: year_start_day = 18'd66109; // 2151
                9'd182: year_start_day = 18'd66474; // 2152
                9'd183: year_start_day = 18'd66840; // 2153
                9'd184: year_start_day = 18'd67205; // 2154
                9'd185: year_start_day = 18'd67570; // 2155
                9'd186: year_start_day = 18'd67935; // 2156
                9'd187: year_start_day = 18'd68301; // 2157
                9'd188: year_start_day = 18'd68666; // 2158
                9'd189: year_start_day = 18'd69031; // 2159
                9'd190: year_start_day = 18'd69396; // 2160
                9'd191: year_start_day = 18'd69762; // 2161
                9'd192: year_start_day = 18'd70127; // 2162
                9'd193: year_start_day = 18'd70492; // 2163
                9'd194: year_start_day = 18'd70857; // 2164
                9'd195: year_start_day = 18'd71223; // 2165
                9'd196: year_start_day = 18'd71588; // 2166
                9'd197: year_start_day = 18'd71953; // 2167
                9'd198: year_start_day = 18'd72318; // 2168
                9'd199: year_start_day = 18'd72684; // 2169
                9'd200: year_start_day = 18'd73049; // 2170
                9'd201: year_start_day = 18'd73414; // 2171
                9'd202: year_start_day = 18'd73779; // 2172
                9'd203: year_start_day = 18'd74145; // 2173
                9'd204: year_start_day = 18'd74510; // 2174
                9'd205: year_start_day = 18'd74875; // 2175
                9'd206: year_start_day = 18'd75240; // 2176
                9'd207: year_start_day = 18'd75606; // 2177
                9'd208: year_start_day = 18'd75971; // 2178
                9'd209: year_start_day = 18'd76336; // 2179
                9'd210: year_start_day = 18'd76701; // 2180
                9'd211: year_start_day = 18'd77067; // 2181
                9'd212: year_start_day = 18'd77432; // 2182
                9'd213: year_start_day = 18'd77797; // 2183
                9'd214: year_start_day = 18'd78162; // 2184
                9'd215: year_start_day = 18'd78528; // 2185
                9'd216: year_start_day = 18'd78893; // 2186
                9'd217: year_start_day = 18'd79258; // 2187
                9'd218: year_start_day = 18'd79623; // 2188
                9'd219: year_start_day = 18'd79989; // 2189
                9'd220: year_start_day = 18'd80354; // 2190
                9'd221: year_start_day = 18'd80719; // 2191
                9'd222: year_start_day = 18'd81084; // 2192
                9'd223: year_start_day = 18'd81450; // 2193
                9'd224: year_start_day = 18'd81815; // 2194
                9'd225: year_start_day = 18'd82180; // 2195
                9'd226: year_start_day = 18'd82545; // 2196
                9'd227: year_start_day = 18'd82911; // 2197
                9'd228: year_start_day = 18'd83276; // 2198
                9'd229: year_start_day = 18'd83641; // 2199
                9'd230: year_start_day = 18'd84006; // 2200
                9'd231: year_start_day = 18'd84371; // 2201
                9'd232: year_start_day = 18'd84736; // 2202
                9'd233: year_start_day = 18'd85101; // 2203
                9'd234: year_start_day = 18'd85466; // 2204
                9'd235: year_start_day = 18'd85832; // 2205
                9'd236: year_start_day = 18'd86197; // 2206
                9'd237: year_start_day = 18'd86562; // 2207
                9'd238: year_start_day = 18'd86927; // 2208
                9'd239: year_start_day = 18'd87293; // 2209
                9'd240: year_start_day = 18'd87658; // 2210
                9'd241: year_start_day = 18'd88023; // 2211
                9'd242: year_start_day = 18'd88388; // 2212
                9'd243: year_start_day = 18'd88754; // 2213
                9'd244: year_start_day = 18'd89119; // 2214
                9'd245: year_start_day = 18'd89484; // 2215
                9'd246: year_start_day = 18'd89849; // 2216
                9'd247: year_start_day = 18'd90215; // 2217
                9'd248: year_start_day = 18'd90580; // 2218
                9'd249: year_start_day = 18'd90945; // 2219
                9'd250: year_start_day = 18'd91310; // 2220
                9'd251: year_start_day = 18'd91676; // 2221
                9'd252: year_start_day = 18'd92041; // 2222
                9'd253: year_start_day = 18'd92406; // 2223
                9'd254: year_start_day = 18'd92771; // 2224
                9'd255: year_start_day = 18'd93137; // 2225
                9'd256: year_start_day = 18'd93502; // 2226
                9'd257: year_start_day = 18'd93867; // 2227
                9'd258: year_start_day = 18'd94232; // 2228
                9'd259: year_start_day = 18'd94598; // 2229
                9'd260: year_start_day = 18'd94963; // 2230
                9'd261: year_start_day = 18'd95328; // 2231
                9'd262: year_start_day = 18'd95693; // 2232
                9'd263: year_start_day = 18'd96059; // 2233
                9'd264: year_start_day = 18'd96424; // 2234
                9'd265: year_start_day = 18'd96789; // 2235
                9'd266: year_start_day = 18'd97154; // 2236
                9'd267: year_start_day = 18'd97520; // 2237
                9'd268: year_start_day = 18'd97885; // 2238
                9'd269: year_start_day = 18'd98250; // 2239
                9'd270: year_start_day = 18'd98615; // 2240
                9'd271: year_start_day = 18'd98981; // 2241
                9'd272: year_start_day = 18'd99346; // 2242
                9'd273: year_start_day = 18'd99711; // 2243
                9'd274: year_start_day = 18'd100076; // 2244
                9'd275: year_start_day = 18'd100442; // 2245
                9'd276: year_start_day = 18'd100807; // 2246
                9'd277: year_start_day = 18'd101172; // 2247
                9'd278: year_start_day = 18'd101537; // 2248
                9'd279: year_start_day = 18'd101903; // 2249
                9'd280: year_start_day = 18'd102268; // 2250
                9'd281: year_start_day = 18'd102633; // 2251
                9'd282: year_start_day = 18'd102998; // 2252
                9'd283: year_start_day = 18'd103364; // 2253
                9'd284: year_start_day = 18'd103729; // 2254
                9'd285: year_start_day = 18'd104094; // 2255
                9'd286: year_start_day = 18'd104459; // 2256
                9'd287: year_start_day = 18'd104825; // 2257
                9'd288: year_start_day = 18'd105190; // 2258
                9'd289: year_start_day = 18'd105555; // 2259
                9'd290: year_start_day = 18'd105920; // 2260
                9'd291: year_start_day = 18'd106286; // 2261
                9'd292: year_start_day = 18'd106651; // 2262
                9'd293: year_start_day = 18'd107016; // 2263
                9'd294: year_start_day = 18'd107381; // 2264
                9'd295: year_start_day = 18'd107747; // 2265
                9'd296: year_start_day = 18'd108112; // 2266
                9'd297: year_start_day = 18'd108477; // 2267
                9'd298: year_start_day = 18'd108842; // 2268
                9'd299: year_start_day = 18'd109208; // 2269
                9'd300: year_start_day = 18'd109573; // 2270
                9'd301: year_start_day = 18'd109938; // 2271
                9'd302: year_start_day = 18'd110303; // 2272
                9'd303: year_start_day = 18'd110669; // 2273
                9'd304: year_start_day = 18'd111034; // 2274
                9'd305: year_start_day = 18'd111399; // 2275
                9'd306: year_start_day = 18'd111764; // 2276
                9'd307: year_start_day = 18'd112130; // 2277
                9'd308: year_start_day = 18'd112495; // 2278
                9'd309: year_start_day = 18'd112860; // 2279
                9'd310: year_start_day = 18'd113225; // 2280
                9'd311: year_start_day = 18'd113591; // 2281
                9'd312: year_start_day = 18'd113956; // 2282
                9'd313: year_start_day = 18'd114321; // 2283
                9'd314: year_start_day = 18'd114686; // 2284
                9'd315: year_start_day = 18'd115052; // 2285
                9'd316: year_start_day = 18'd115417; // 2286
                9'd317: year_start_day = 18'd115782; // 2287
                9'd318: year_start_day = 18'd116147; // 2288
                9'd319: year_start_day = 18'd116513; // 2289
                9'd320: year_start_day = 18'd116878; // 2290
                9'd321: year_start_day = 18'd117243; // 2291
                9'd322: year_start_day = 18'd117608; // 2292
                9'd323: year_start_day = 18'd117974; // 2293
                9'd324: year_start_day = 18'd118339; // 2294
                9'd325: year_start_day = 18'd118704; // 2295
                9'd326: year_start_day = 18'd119069; // 2296
                9'd327: year_start_day = 18'd119435; // 2297
                9'd328: year_start_day = 18'd119800; // 2298
                9'd329: year_start_day = 18'd120165; // 2299
                9'd330: year_start_day = 18'd120530; // 2300
                9'd331: year_start_day = 18'd120895; // 2301
                9'd332: year_start_day = 18'd121260; // 2302
                9'd333: year_start_day = 18'd121625; // 2303
                9'd334: year_start_day = 18'd121990; // 2304
                9'd335: year_start_day = 18'd122356; // 2305
                9'd336: year_start_day = 18'd122721; // 2306
                9'd337: year_start_day = 18'd123086; // 2307
                9'd338: year_start_day = 18'd123451; // 2308
                9'd339: year_start_day = 18'd123817; // 2309
                9'd340: year_start_day = 18'd124182; // 2310
                9'd341: year_start_day = 18'd124547; // 2311
                9'd342: year_start_day = 18'd124912; // 2312
                9'd343: year_start_day = 18'd125278; // 2313
                9'd344: year_start_day = 18'd125643; // 2314
                9'd345: year_start_day = 18'd126008; // 2315
                9'd346: year_start_day = 18'd126373; // 2316
                9'd347: year_start_day = 18'd126739; // 2317
                9'd348: year_start_day = 18'd127104; // 2318
                9'd349: year_start_day = 18'd127469; // 2319
                9'd350: year_start_day = 18'd127834; // 2320
                9'd351: year_start_day = 18'd128200; // 2321
                9'd352: year_start_day = 18'd128565; // 2322
                9'd353: year_start_day = 18'd128930; // 2323
                9'd354: year_start_day = 18'd129295; // 2324
                9'd355: year_start_day = 18'd129661; // 2325
                9'd356: year_start_day = 18'd130026; // 2326
                9'd357: year_start_day = 18'd130391; // 2327
                9'd358: year_start_day = 18'd130756; // 2328
                9'd359: year_start_day = 18'd131122; // 2329
                9'd360: year_start_day = 18'd131487; // 2330
                9'd361: year_start_day = 18'd131852; // 2331
                9'd362: year_start_day = 18'd132217; // 2332
                9'd363: year_start_day = 18'd132583; // 2333
                9'd364: year_start_day = 18'd132948; // 2334
                9'd365: year_start_day = 18'd133313; // 2335
                9'd366: year_start_day = 18'd133678; // 2336
                9'd367: year_start_day = 18'd134044; // 2337
                9'd368: year_start_day = 18'd134409; // 2338
                9'd369: year_start_day = 18'd134774; // 2339
                9'd370: year_start_day = 18'd135139; // 2340
                9'd371: year_start_day = 18'd135505; // 2341
                9'd372: year_start_day = 18'd135870; // 2342
                9'd373: year_start_day = 18'd136235; // 2343
                9'd374: year_start_day = 18'd136600; // 2344
                9'd375: year_start_day = 18'd136966; // 2345
                9'd376: year_start_day = 18'd137331; // 2346
                9'd377: year_start_day = 18'd137696; // 2347
                9'd378: year_start_day = 18'd138061; // 2348
                9'd379: year_start_day = 18'd138427; // 2349
                9'd380: year_start_day = 18'd138792; // 2350
                9'd381: year_start_day = 18'd139157; // 2351
                9'd382: year_start_day = 18'd139522; // 2352
                9'd383: year_start_day = 18'd139888; // 2353
                9'd384: year_start_day = 18'd140253; // 2354
                9'd385: year_start_day = 18'd140618; // 2355
                9'd386: year_start_day = 18'd140983; // 2356
                9'd387: year_start_day = 18'd141349; // 2357
                9'd388: year_start_day = 18'd141714; // 2358
                9'd389: year_start_day = 18'd142079; // 2359
                9'd390: year_start_day = 18'd142444; // 2360
                9'd391: year_start_day = 18'd142810; // 2361
                9'd392: year_start_day = 18'd143175; // 2362
                9'd393: year_start_day = 18'd143540; // 2363
                9'd394: year_start_day = 18'd143905; // 2364
                9'd395: year_start_day = 18'd144271; // 2365
                9'd396: year_start_day = 18'd144636; // 2366
                9'd397: year_start_day = 18'd145001; // 2367
                9'd398: year_start_day = 18'd145366; // 2368
                9'd399: year_start_day = 18'd145732; // 2369
                9'd400: year_start_day = 18'd146097; // 2370
                9'd401: year_start_day = 18'd146462; // 2371
                9'd402: year_start_day = 18'd146827; // 2372
                9'd403: year_start_day = 18'd147193; // 2373
                9'd404: year_start_day = 18'd147558; // 2374
                9'd405: year_start_day = 18'd147923; // 2375
                9'd406: year_start_day = 18'd148288; // 2376
                9'd407: year_start_day = 18'd148654; // 2377
                9'd408: year_start_day = 18'd149019; // 2378
                9'd409: year_start_day = 18'd149384; // 2379
                9'd410: year_start_day = 18'd149749; // 2380
                9'd411: year_start_day = 18'd150115; // 2381
                9'd412: year_start_day = 18'd150480; // 2382
                9'd413: year_start_day = 18'd150845; // 2383
                9'd414: year_start_day = 18'd151210; // 2384
                9'd415: year_start_day = 18'd151576; // 2385
                9'd416: year_start_day = 18'd151941; // 2386
                9'd417: year_start_day = 18'd152306; // 2387
                9'd418: year_start_day = 18'd152671; // 2388
                9'd419: year_start_day = 18'd153037; // 2389
                9'd420: year_start_day = 18'd153402; // 2390
                9'd421: year_start_day = 18'd153767; // 2391
                9'd422: year_start_day = 18'd154132; // 2392
                9'd423: year_start_day = 18'd154498; // 2393
                9'd424: year_start_day = 18'd154863; // 2394
                9'd425: year_start_day = 18'd155228; // 2395
                9'd426: year_start_day = 18'd155593; // 2396
                9'd427: year_start_day = 18'd155959; // 2397
                9'd428: year_start_day = 18'd156324; // 2398
                9'd429: year_start_day = 18'd156689; // 2399
                9'd430: year_start_day = 18'd157054; // 2400
                9'd431: year_start_day = 18'd157420; // 2401
                9'd432: year_start_day = 18'd157785; // 2402
                9'd433: year_start_day = 18'd158150; // 2403
                9'd434: year_start_day = 18'd158515; // 2404
                9'd435: year_start_day = 18'd158881; // 2405
                9'd436: year_start_day = 18'd159246; // 2406
                9'd437: year_start_day = 18'd159611; // 2407
                9'd438: year_start_day = 18'd159976; // 2408
                9'd439: year_start_day = 18'd160342; // 2409
                9'd440: year_start_day = 18'd160707; // 2410
                9'd441: year_start_day = 18'd161072; // 2411
                9'd442: year_start_day = 18'd161437; // 2412
                9'd443: year_start_day = 18'd161803; // 2413
                9'd444: year_start_day = 18'd162168; // 2414
                9'd445: year_start_day = 18'd162533; // 2415
                default: year_start_day = 18'd0;
            endcase
        end
    endfunction

    function is_leap_year;
        input [8:0] idx;
        begin
            case (idx)
                9'd2: is_leap_year = 1'b1; // 1972
                9'd6: is_leap_year = 1'b1; // 1976
                9'd10: is_leap_year = 1'b1; // 1980
                9'd14: is_leap_year = 1'b1; // 1984
                9'd18: is_leap_year = 1'b1; // 1988
                9'd22: is_leap_year = 1'b1; // 1992
                9'd26: is_leap_year = 1'b1; // 1996
                9'd30: is_leap_year = 1'b1; // 2000
                9'd34: is_leap_year = 1'b1; // 2004
                9'd38: is_leap_year = 1'b1; // 2008
                9'd42: is_leap_year = 1'b1; // 2012
                9'd46: is_leap_year = 1'b1; // 2016
                9'd50: is_leap_year = 1'b1; // 2020
                9'd54: is_leap_year = 1'b1; // 2024
                9'd58: is_leap_year = 1'b1; // 2028
                9'd62: is_leap_year = 1'b1; // 2032
                9'd66: is_leap_year = 1'b1; // 2036
                9'd70: is_leap_year = 1'b1; // 2040
                9'd74: is_leap_year = 1'b1; // 2044
                9'd78: is_leap_year = 1'b1; // 2048
                9'd82: is_leap_year = 1'b1; // 2052
                9'd86: is_leap_year = 1'b1; // 2056
                9'd90: is_leap_year = 1'b1; // 2060
                9'd94: is_leap_year = 1'b1; // 2064
                9'd98: is_leap_year = 1'b1; // 2068
                9'd102: is_leap_year = 1'b1; // 2072
                9'd106: is_leap_year = 1'b1; // 2076
                9'd110: is_leap_year = 1'b1; // 2080
                9'd114: is_leap_year = 1'b1; // 2084
                9'd118: is_leap_year = 1'b1; // 2088
                9'd122: is_leap_year = 1'b1; // 2092
                9'd126: is_leap_year = 1'b1; // 2096
                9'd134: is_leap_year = 1'b1; // 2104
                9'd138: is_leap_year = 1'b1; // 2108
                9'd142: is_leap_year = 1'b1; // 2112
                9'd146: is_leap_year = 1'b1; // 2116
                9'd150: is_leap_year = 1'b1; // 2120
                9'd154: is_leap_year = 1'b1; // 2124
                9'd158: is_leap_year = 1'b1; // 2128
                9'd162: is_leap_year = 1'b1; // 2132
                9'd166: is_leap_year = 1'b1; // 2136
                9'd170: is_leap_year = 1'b1; // 2140
                9'd174: is_leap_year = 1'b1; // 2144
                9'd178: is_leap_year = 1'b1; // 2148
                9'd182: is_leap_year = 1'b1; // 2152
                9'd186: is_leap_year = 1'b1; // 2156
                9'd190: is_leap_year = 1'b1; // 2160
                9'd194: is_leap_year = 1'b1; // 2164
                9'd198: is_leap_year = 1'b1; // 2168
                9'd202: is_leap_year = 1'b1; // 2172
                9'd206: is_leap_year = 1'b1; // 2176
                9'd210: is_leap_year = 1'b1; // 2180
                9'd214: is_leap_year = 1'b1; // 2184
                9'd218: is_leap_year = 1'b1; // 2188
                9'd222: is_leap_year = 1'b1; // 2192
                9'd226: is_leap_year = 1'b1; // 2196
                9'd234: is_leap_year = 1'b1; // 2204
                9'd238: is_leap_year = 1'b1; // 2208
                9'd242: is_leap_year = 1'b1; // 2212
                9'd246: is_leap_year = 1'b1; // 2216
                9'd250: is_leap_year = 1'b1; // 2220
                9'd254: is_leap_year = 1'b1; // 2224
                9'd258: is_leap_year = 1'b1; // 2228
                9'd262: is_leap_year = 1'b1; // 2232
                9'd266: is_leap_year = 1'b1; // 2236
                9'd270: is_leap_year = 1'b1; // 2240
                9'd274: is_leap_year = 1'b1; // 2244
                9'd278: is_leap_year = 1'b1; // 2248
                9'd282: is_leap_year = 1'b1; // 2252
                9'd286: is_leap_year = 1'b1; // 2256
                9'd290: is_leap_year = 1'b1; // 2260
                9'd294: is_leap_year = 1'b1; // 2264
                9'd298: is_leap_year = 1'b1; // 2268
                9'd302: is_leap_year = 1'b1; // 2272
                9'd306: is_leap_year = 1'b1; // 2276
                9'd310: is_leap_year = 1'b1; // 2280
                9'd314: is_leap_year = 1'b1; // 2284
                9'd318: is_leap_year = 1'b1; // 2288
                9'd322: is_leap_year = 1'b1; // 2292
                9'd326: is_leap_year = 1'b1; // 2296
                9'd334: is_leap_year = 1'b1; // 2304
                9'd338: is_leap_year = 1'b1; // 2308
                9'd342: is_leap_year = 1'b1; // 2312
                9'd346: is_leap_year = 1'b1; // 2316
                9'd350: is_leap_year = 1'b1; // 2320
                9'd354: is_leap_year = 1'b1; // 2324
                9'd358: is_leap_year = 1'b1; // 2328
                9'd362: is_leap_year = 1'b1; // 2332
                9'd366: is_leap_year = 1'b1; // 2336
                9'd370: is_leap_year = 1'b1; // 2340
                9'd374: is_leap_year = 1'b1; // 2344
                9'd378: is_leap_year = 1'b1; // 2348
                9'd382: is_leap_year = 1'b1; // 2352
                9'd386: is_leap_year = 1'b1; // 2356
                9'd390: is_leap_year = 1'b1; // 2360
                9'd394: is_leap_year = 1'b1; // 2364
                9'd398: is_leap_year = 1'b1; // 2368
                9'd402: is_leap_year = 1'b1; // 2372
                9'd406: is_leap_year = 1'b1; // 2376
                9'd410: is_leap_year = 1'b1; // 2380
                9'd414: is_leap_year = 1'b1; // 2384
                9'd418: is_leap_year = 1'b1; // 2388
                9'd422: is_leap_year = 1'b1; // 2392
                9'd426: is_leap_year = 1'b1; // 2396
                9'd430: is_leap_year = 1'b1; // 2400
                9'd434: is_leap_year = 1'b1; // 2404
                9'd438: is_leap_year = 1'b1; // 2408
                9'd442: is_leap_year = 1'b1; // 2412
                default: is_leap_year = 1'b0;
            endcase
        end
    endfunction

    // =========================================================================
    // [4]  絶対日数  ->  年インデックス + 年内通算日
    //      446エントリを全走査し、start_day <= abs_day を満たす最後のエントリを採用
    // =========================================================================
    reg [8:0] year_idx;   // 0..445  (actual year = 1970 + year_idx)
    reg [8:0] doy;        // 0-based day-of-year

    always @(*) begin : blk_year
        integer i;
        year_idx = 9'd0;
        for (i = 0; i <= 445; i = i + 1) begin
            if (abs_day_w[17:0] >= year_start_day(i[8:0])) begin
                year_idx = i[8:0];
            end
        end
        doy = abs_day_w[8:0] - year_start_day(year_idx);
    end

    // =========================================================================
    // [5]  年内通算日  ->  月・日 (うるう年対応)
    // =========================================================================
    reg [3:0] month_r;
    reg [4:0] day_r;

    always @(*) begin : blk_month
        integer m;
        reg [4:0] dim;
        reg [8:0] rem;

        rem     = doy;
        month_r = 4'd1;

        for (m = 1; m <= 12; m = m + 1) begin
            case (m)
                1,3,5,7,8,10,12: dim = 5'd31;
                4,6,9,11:        dim = 5'd30;
                2:               dim = is_leap_year(year_idx) ? 5'd29 : 5'd28;
                default:         dim = 5'd31;
            endcase
            if (rem >= {4'b0, dim}) begin
                rem     = rem - {4'b0, dim};
                month_r = month_r + 4'd1;
            end
        end
        day_r = rem[4:0] + 5'd1;
    end

    // =========================================================================
    // [6]  バイナリ -> BCD変換  (4ビットニブル明示抽出)
    // =========================================================================
    function [7:0] b2bcd8;
        input [6:0] b;
        reg [3:0] t, o;
        begin
            t = b / 7'd10;
            o = b % 7'd10;
            b2bcd8 = {t[3:0], o[3:0]};
        end
    endfunction

    function [15:0] b2bcd16;
        input [13:0] b;
        reg [3:0] th, hu, te, on;
        begin
            th = b / 14'd1000;
            hu = (b % 14'd1000) / 14'd100;
            te = (b % 14'd100)  / 14'd10;
            on =  b % 14'd10;
            b2bcd16 = {th[3:0], hu[3:0], te[3:0], on[3:0]};
        end
    endfunction


    // 6桁BCD (000000-999999) -> 24ビット {百万,十万,万,千,百,十,一} (上位unused)
    function [23:0] b2bcd24;
        input [19:0] b;
        reg [3:0] d5, d4, d3, d2, d1, d0;
        begin
            d5 = b / 20'd100000;
            d4 = (b % 20'd100000) / 20'd10000;
            d3 = (b % 20'd10000)  / 20'd1000;
            d2 = (b % 20'd1000)   / 20'd100;
            d1 = (b % 20'd100)    / 20'd10;
            d0 =  b % 20'd10;
            b2bcd24 = {d5[3:0], d4[3:0], d3[3:0], d2[3:0], d1[3:0], d0[3:0]};
        end
    endfunction
    // =========================================================================
    // [7]  出力レジスタ  (1クロック遅延)
    // =========================================================================
    wire [13:0] year_bin = 14'd1970 + {5'b0, year_idx};

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            bcd_year  <= 16'h1970;
            bcd_month <= 8'h01;
            bcd_day   <= 8'h01;
            bcd_hour  <= 8'h09;
            bcd_min   <= 8'h00;
            bcd_sec   <= 8'h00;
            bcd_usec  <= 24'h000000;
        end else begin
            bcd_year  <= b2bcd16(year_bin);
            bcd_month <= b2bcd8({3'b0, month_r});
            bcd_day   <= b2bcd8({2'b0, day_r});
            bcd_hour  <= b2bcd8(hour_w[6:0]);
            bcd_min   <= b2bcd8(min_w[6:0]);
            bcd_sec   <= b2bcd8(sec_w[6:0]);
            bcd_usec  <= b2bcd24(usec_w);
        end
    end

endmodule