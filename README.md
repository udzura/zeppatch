# zeppatch
Z80 emulator in (almost) pure ruby + spinel

[実装ロードマップ](docs/roadmap.md)

## 4 バイトのプログラムを動かす

[ステップ 1 のサンプル](examples/step1.rb) では、`NOP`、`LD A, 0x2A`、`HALT` の順に実行し、1 命令ごとに PC、A、消費したクロック数（T）を表示します。

[`spinel`](https://github.com/matz/spinel) と C コンパイラが使える環境で、次のようにビルドします。

```sh
mkdir -p build
spinel examples/step1.rb -o build/step1
./build/step1
```

CRuby では `ruby examples/step1.rb` で同じ結果が得られます。

```text
PC=0001 A=00 4 T
PC=0003 A=2A 7 T
PC=0004 A=2A 4 T
HALT (15 T)
```

[`Zeppatch::CPU`](lib/zeppatch/cpu.rb) にはメモリを渡します。サンプルでは 64 KiB の [`Zeppatch::RAM`](lib/zeppatch/ram.rb) を使っています。

- `cpu.step` は 1 命令分の T 数を返します。`cpu.t_states` はその累計です。現在は `HALT` 後に `step` を呼んでも状態は変わらず、0 を返します。
- `cpu.run(n)` は最大 n 命令を実行します。`HALT` で停止すると `:halted`、上限に達すると `:limit_reached` を返します。上限で中断した場合は続きから実行できます。
- 未実装の命令を読むと、PC をその命令の先頭に戻し、命令コードとアドレスを含む例外を送出します。

## テスト

CRuby 4.0.5 と Spinel 2026.10.25+7289 (`834784a9c`) で確認しています。どちらも成功すると `OK` を表示します。

```sh
ruby test/step1.rb
mkdir -p build
spinel test/step1.rb -o build/test-step1
./build/test-step1
```
