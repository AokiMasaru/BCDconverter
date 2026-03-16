# ==============================================================================
# Makefile: bcd_iso8601 シミュレーション (iverilog)
# ==============================================================================

# ツール
IVERILOG = iverilog
VVP      = vvp

# ソースファイル
RTL = bcd_iso8601.v
TB  = tb_bcd_iso8601.v

# 出力
SIM = sim

# iverilog オプション
IVFLAGS = -Wall -Wno-timescale -g2001

# デフォルトターゲット
.PHONY: all
all: run

# コンパイル
$(SIM): $(RTL) $(TB)
	$(IVERILOG) $(IVFLAGS) -o $(SIM) $(RTL) $(TB)

# コンパイルのみ
.PHONY: compile
compile: $(SIM)

# コンパイル + 実行
.PHONY: run
run: $(SIM)
	$(VVP) $(SIM)

# VCD波形ダンプ付き実行 (GTKWave等で参照可能)
.PHONY: wave
wave: $(SIM)
	$(VVP) $(SIM) -lxt2

# クリーン
.PHONY: clean
clean:
	rm -f $(SIM) *.vcd *.lxt2 *.fst

# ヘルプ
.PHONY: help
help:
	@echo "使い方:"
	@echo "  make          # コンパイル + 実行"
	@echo "  make compile  # コンパイルのみ"
	@echo "  make run      # コンパイル + 実行"
	@echo "  make wave     # コンパイル + VCD波形付き実行"
	@echo "  make clean    # 生成ファイルを削除"