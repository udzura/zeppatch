require_relative "null_ports"

module Zeppatch
  class CPU
    # F:  7   6   5   4   3    2   1   0
    #     S   Z   -   H   -   P/V  N   C
    FLAG_S  = 0x80
    FLAG_Z  = 0x40
    FLAG_H  = 0x10
    FLAG_PV = 0x04
    FLAG_N  = 0x02
    FLAG_C  = 0x01

    attr_reader :pc, :t_states
    attr_reader :a, :f, :b, :c, :d, :e, :h, :l

    def initialize(memory, pc = 0, ports: NullPorts.new)
      @memory = memory
      @ports = ports
      @pc = pc & 0xFFFF
      @a, @f = 0, 0
      @b, @c = 0, 0
      @d, @e = 0, 0
      @h, @l = 0, 0
      @halted = false
      @t_states = 0
    end

    def halted?
      @halted
    end

    def zero_flag?
      (@f & FLAG_Z) != 0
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
                when 0x80 # ADD A, B
                  # ADD, SUB and CP use the same register encoding.
                  #   7 6   5 4 3   2 1 0
                  # +-----+-------+-------+
                  # | 1 0 | o o o | s s s |
                  # +-----+-------+-------+
                  #  fixed    op     src
                  # ooo = 000 (ADD), 010 (SUB), 111 (CP). Here sss = 000 (B).
                  @a = add8(@a, @b)
                  4
                when 0x90 # SUB B
                  @a = subtract8(@a, @b)
                  4
                when 0xB8 # CP B
                  # Keep the flags from A - B and discard the difference.
                  subtract8(@a, @b)
                  4
                when 0x05 # DEC B
                  #   7 6   5 4 3   2 1 0
                  # +-----+-------+-------+
                  # | 0 0 | d d d | 1 0 1 |
                  # +-----+-------+-------+
                  #  fixed   dest    fixed
                  # ddd = 000 (B). DEC preserves the previous carry flag.
                  carry = @f & FLAG_C
                  @b = subtract8(@b, 1)
                  @f = (@f & ~FLAG_C) | carry
                  4
                when 0x18 # JR e
                  jump_relative(true)
                when 0x20 # JR NZ, e
                  # Conditional JR uses cc = 00 (NZ) or 01 (Z) here.
                  #   7 6 5   4 3   2 1 0
                  # +-------+-----+-------+
                  # | 0 0 1 | c c | 0 0 0 |
                  # +-------+-----+-------+
                  #   fixed  cond.   fixed
                  jump_relative(!zero_flag?)
                when 0x28 # JR Z, e
                  jump_relative(zero_flag?)
                when 0xD3 # OUT (n), A
                  #   7 6 5 4   3   2 1 0       next byte
                  # +---------+---+-------+    +----------+
                  # | 1 1 0 1 | d | 0 1 1 |    |    n     |
                  # +---------+---+-------+    +----------+
                  # d = 0: OUT, d = 1: IN. Both take 4 + 3 + 4 T.
                  @ports.output(immediate_port, @a)
                  11
                when 0xDB # IN A, (n)
                  @a = @ports.input(immediate_port) & 0xFF
                  11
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

    def immediate_port
      # A supplies the high byte, including its old value before IN replaces it.
      (@a << 8) | fetch8
    end

    def signed8(byte)
      byte < 0x80 ? byte : byte - 0x100
    end

    # S and Z use the byte stored in the CPU. Overflow uses the full signed result.
    def result_flags(byte, signed_result)
      flags = byte & FLAG_S
      flags |= FLAG_Z if byte == 0
      flags |= FLAG_PV if signed_result < -128 || signed_result > 127
      flags
    end

    def add8(left, right)
      sum = left + right
      result = sum & 0xFF
      @f = result_flags(result, signed8(left) + signed8(right))
      @f |= FLAG_H if (left & 0x0F) + (right & 0x0F) > 0x0F
      @f |= FLAG_C if sum > 0xFF
      result
    end

    def subtract8(left, right)
      result = (left - right) & 0xFF
      @f = result_flags(result, signed8(left) - signed8(right)) | FLAG_N
      # H signals a borrow across the 4-bit boundary, C across the 8-bit boundary.
      @f |= FLAG_H if (left & 0x0F) < (right & 0x0F)
      @f |= FLAG_C if left < right
      result
    end

    def jump_relative(taken)
      # Reading the displacement puts PC at the next instruction, even if we fall through.
      displacement = signed8(fetch8)
      return 7 unless taken # 4 T for the opcode and 3 T for the displacement

      @pc = (@pc + displacement) & 0xFFFF
      12 # Taking the jump adds 5 T.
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
