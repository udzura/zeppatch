module Zeppatch
  class CPU
    attr_reader :pc, :t_states
    attr_reader :a, :b, :c, :d, :e, :h, :l

    def initialize(memory, pc = 0)
      @memory = memory
      @pc = pc & 0xFFFF
      @a = 0
      @b, @c = 0, 0
      @d, @e = 0, 0
      @h, @l = 0, 0
      @halted = false
      @t_states = 0
    end

    def halted?
      @halted
    end

    def bc
      (@b << 8) | @c
    end

    def de
      (@d << 8) | @e
    end

    def hl
      (@h << 8) | @l
    end

    def step
      return 0 if @halted

      start_pc = @pc
      opcode = fetch8
      elapsed = case opcode
                when 0x00 # NOP
                  4
                when 0x01, 0x11, 0x21 # LD BC/DE/HL, nn
                  #   7 6   5 4   3 2 1 0
                  # +-----+-----+---------+
                  # | 0 0 | p p | 0 0 0 1 |
                  # +-----+-----+---------+
                  #  fixed  pair    fixed
                  # pp selects the pair (00 = BC, 01 = DE, 10 = HL).
                  # pp = 11 gives 0x31 (LD SP, nn), planned for step 5.
                  load_pair(opcode)
                  10
                when 0x06, 0x0E, 0x16, 0x1E, 0x26, 0x2E, 0x36, 0x3E
                  # LD r, n / LD (HL), n. The next byte is n.
                  #   7 6   5 4 3   2 1 0
                  # +-----+-------+-------+
                  # | 0 0 | d d d | 1 1 0 |
                  # +-----+-------+-------+
                  #  fixed   dest    fixed
                  # ddd selects B, C, D, E, H, L, (HL) or A.
                  dest = (opcode >> 3) & 0b111
                  write_operand(dest, fetch8)
                  # Writing to (HL) adds 3 T to the 7 T immediate load.
                  dest == 6 ? 10 : 7
                when 0x32 # LD (nn), A
                  @memory.write8(fetch16, @a)
                  13
                when 0x76 # HALT
                  # 01 110 110 occupies the (HL), (HL) slot. Match it before the LD range.
                  @halted = true
                  4
                when 0x40..0x7F # LD
                  # LD encodes both operands in this byte.
                  #   7 6   5 4 3   2 1 0
                  # +-----+-------+-------+
                  # | 0 1 | d d d | s s s |
                  # +-----+-------+-------+
                  #  fixed   dest     src
                  dest = (opcode >> 3) & 0b111
                  src = opcode & 0b111
                  write_operand(dest, read_operand(src))
                  # Code 6 on either side adds one memory access (3 T) to the 4 T fetch.
                  (dest == 6 || src == 6) ? 7 : 4
                else
                  @pc = start_pc
                  raise sprintf("Unsupported opcode 0x%02X at 0x%04X", opcode, start_pc)
                end
      @t_states += elapsed
      elapsed
    end

    def run(max_instructions)
      count = 0
      while !@halted && count < max_instructions
        step
        count += 1
      end
      @halted ? :halted : :limit_reached
    end

    private

    def fetch8
      byte = @memory.read8(@pc)
      @pc = (@pc + 1) & 0xFFFF
      byte
    end

    def fetch16
      low = fetch8
      high = fetch8
      (high << 8) | low
    end

    def load_pair(opcode)
      low = fetch8
      high = fetch8
      case opcode
      when 0x01
        @b, @c = high, low
      when 0x11
        @d, @e = high, low
      when 0x21
        @h, @l = high, low
      end
    end

    # Operand code 6 selects the byte in memory addressed by HL.
    def read_operand(code)
      case code
      when 0 then @b
      when 1 then @c
      when 2 then @d
      when 3 then @e
      when 4 then @h
      when 5 then @l
      when 6 then @memory.read8(hl)
      when 7 then @a
      end
    end

    def write_operand(code, value)
      case code
      when 0 then @b = value
      when 1 then @c = value
      when 2 then @d = value
      when 3 then @e = value
      when 4 then @h = value
      when 5 then @l = value
      when 6 then @memory.write8(hl, value)
      when 7 then @a = value
      end
    end
  end
end
