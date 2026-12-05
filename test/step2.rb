require_relative "../lib/zeppatch/ram"
require_relative "../lib/zeppatch/cpu"

def load_program(ram, bytes, start = 0)
  bytes.each_with_index do |byte, offset|
    ram.write8(start + offset, byte)
  end
  Zeppatch::CPU.new(ram, start)
end

def test_register_pairs
  ram = Zeppatch::RAM.new
  cpu = load_program(ram, [
    0x01, 0xCD, 0xAB, # LD BC, 0xABCD
    0x11, 0x76, 0x98, # LD DE, 0x9876
    0x21, 0x34, 0x12, # LD HL, 0x1234
    0x2E, 0x56        # LD L, 0x56
  ])
  raise "LD BC, nn" unless cpu.step == 10 && cpu.b == 0xAB && cpu.c == 0xCD
  raise "LD DE, nn" unless cpu.step == 10 && cpu.d == 0x98 && cpu.e == 0x76
  raise "LD HL, nn" unless cpu.step == 10 && cpu.h == 0x12 && cpu.l == 0x34
  raise "LD L, n" unless cpu.step == 7 && cpu.hl == 0x1256
  raise "other pairs changed" unless cpu.bc == 0xABCD && cpu.de == 0x9876
  raise "PC after pair loads" unless cpu.pc == 11
end

def test_memory_copy
  ram = Zeppatch::RAM.new
  cpu = load_program(ram, [
    0x21, 0x34, 0x12, # LD HL, 0x1234
    0x36, 0x2A,       # LD (HL), 0x2A
    0x7E,             # LD A, (HL)
    0x32, 0x00, 0x80, # LD (0x8000), A
    0x76              # HALT
  ])
  raise "load address" unless cpu.step == 10 && cpu.hl == 0x1234
  raise "LD (HL), n" unless cpu.step == 10 && ram.read8(0x1234) == 0x2A
  raise "LD A, (HL)" unless cpu.step == 7 && cpu.a == 0x2A
  raise "LD (nn), A" unless cpu.step == 13 && ram.read8(0x8000) == 0x2A
  raise "copy changed source" unless cpu.hl == 0x1234 && ram.read8(0x1234) == 0x2A
  raise "end of copy" unless cpu.step == 4 && cpu.halted? && cpu.pc == 10 && cpu.t_states == 44
end

def test_fetch16_wrap
  ram = Zeppatch::RAM.new
  cpu = load_program(ram, [0x21, 0xFE, 0xCA], 0xFFFE)
  raise "16-bit immediate wraps" unless cpu.step == 10 && cpu.hl == 0xCAFE && cpu.pc == 1

  cpu = load_program(ram, [0x3E, 0x57, 0x32, 0x10, 0x80], 0xFFFC)
  cpu.step
  raise "16-bit address wraps" unless cpu.step == 13 && ram.read8(0x8010) == 0x57 && cpu.pc == 1
end

# Check the entire 0x40..0x7F table, including HALT in the (HL), (HL) slot.
def test_transfer_table
  ram = Zeppatch::RAM.new
  setup = [
    0x06, 0x11, 0x0E, 0x22, # LD B, 0x11 / LD C, 0x22
    0x16, 0x33, 0x1E, 0x44, # LD D, 0x33 / LD E, 0x44
    0x26, 0x55, 0x2E, 0x66, # LD H, 0x55 / LD L, 0x66
    0x3E, 0x88              # LD A, 0x88
  ]
  8.times do |dest|
    8.times do |src|
      cpu = load_program(ram, setup)
      7.times { raise "LD r, n timing" unless cpu.step == 7 }
      ram.write8(0x5566, 0x77)
      # Build 01 ddd sss. Multiplying dest by 8 leaves the low 3 bits for src.
      opcode = 0x40 + dest * 8 + src
      ram.write8(setup.length, opcode)

      expected = [0x11, 0x22, 0x33, 0x44, 0x55, 0x66, 0x77, 0x88]
      expected[dest] = expected[src]
      halted = opcode == 0x76
      timing = !halted && (dest == 6 || src == 6) ? 7 : 4
      elapsed = cpu.step
      # Check memory at the original HL even if the instruction changed H or L.
      actual = [cpu.b, cpu.c, cpu.d, cpu.e, cpu.h, cpu.l, ram.read8(0x5566), cpu.a]
      raise sprintf("wrong transfer for 0x%02X", opcode) unless actual == expected
      raise sprintf("wrong timing for 0x%02X", opcode) unless elapsed == timing
      raise "PC or HALT" unless cpu.pc == 15 && cpu.halted? == halted
    end
  end
end

test_register_pairs
test_memory_copy
test_fetch16_wrap
test_transfer_table
puts "OK"
