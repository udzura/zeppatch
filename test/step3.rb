require_relative "program"

# Compare the six documented bits of F: S Z - H - P/V N C.
def check_flags(cpu, expected)
  actual = cpu.f & 0b1101_0111
  raise sprintf("expected F=%02X, got %02X", expected, actual) unless actual == expected
end

def test_add
  ram = Zeppatch::RAM.new
  [
    # A, B, result, flags
    [0x0F, 1, 0x10, 0x10], # H
    [0x7F, 1, 0x80, 0x94], # S H P/V
    [0xFF, 1, 0x00, 0x51], # Z H C
    [0x80, 0x80, 0, 0x45]  # Z P/V C
  ].each do |row|
    a, b, sum, flags = row
    cpu = load_program(ram, [0x3E, a, 0x06, b, 0x80])
    cpu.run(2)
    raise "ADD A, B" unless cpu.step == 4 && cpu.a == sum && cpu.b == b
    check_flags(cpu, flags)
  end
end

def test_decrement
  ram = Zeppatch::RAM.new
  # 0xFF + 1 sets C. Decrementing B to zero must keep C set.
  cpu = load_program(ram, [0x3E, 0xFF, 0x06, 1, 0x80, 0x05])
  cpu.run(3)
  raise "DEC B" unless cpu.step == 4 && cpu.b == 0 && cpu.a == 0
  check_flags(cpu, 0x43) # Z N C

  # Even when B wraps, DEC must keep a clear C clear.
  cpu = load_program(ram, [0x06, 0, 0x05, 0x06, 0x80, 0x05])
  cpu.run(2)
  raise "DEC wraps" unless cpu.b == 0xFF
  check_flags(cpu, 0x92) # S H N
  cpu.run(2)
  raise "DEC overflows" unless cpu.b == 0x7F
  check_flags(cpu, 0x16) # H P/V N
end

def test_subtract_and_compare
  ram = Zeppatch::RAM.new
  [
    # A, B, difference, flags
    [0x2A, 0x2A, 0, 0x42], # Z N
    [0x00, 1, 0xFF, 0x93], # S H N C
    [0x80, 1, 0x7F, 0x16], # H P/V N
    [0x12, 1, 0x11, 0x02]  # N
  ].each do |row|
    a, b, difference, flags = row
    cpu = load_program(ram, [0x3E, a, 0x06, b, 0xB8, 0x90])
    cpu.run(2)
    raise "CP B preserves A" unless cpu.step == 4 && cpu.a == a && cpu.b == b
    check_flags(cpu, flags)
    raise "SUB B" unless cpu.step == 4 && cpu.a == difference && cpu.b == b
    check_flags(cpu, flags)
  end
end

def test_relative_jumps
  ram = Zeppatch::RAM.new
  # Both signed displacement limits, with address wrap in each direction.
  cpu = load_program(ram, [0x18, 0x7F], 0xFFF0)
  raise "JR +127" unless cpu.step == 12 && cpu.pc == 0x0071
  cpu = load_program(ram, [0x18, 0x80], 0xFFFF)
  raise "JR -128" unless cpu.step == 12 && cpu.pc == 0xFF81

  cpu = load_program(ram, [
    0x3E, 1, 0x06, 1, 0xB8, # LD A, 1 / LD B, 1 / CP B
    0x28, 1, 0x76,           # JR Z skips HALT
    0x06, 2, 0xB8,           # LD B, 2 / CP B
    0x28, 0xFE               # JR Z falls through
  ])
  cpu.run(3)
  raise "JR Z taken" unless cpu.step == 12 && cpu.pc == 8
  check_flags(cpu, 0x42)
  cpu.run(2)
  raise "JR Z not taken" unless cpu.step == 7 && cpu.pc == 13
  check_flags(cpu, 0x93)
end

def test_countdown_loop
  ram = Zeppatch::RAM.new
  cpu = load_program(ram, [
    0x3E, 0, 0x06, 3,       # LD A, 0 / LD B, 3
    0x80, 0x05, 0x20, 0xFC, # ADD A, B / DEC B / JR NZ, 0x0004
    0x32, 0, 0x80, 0x76     # LD (0x8000), A / HALT
  ])
  cpu.run(2)
  [3, 5, 6].each do |total|
    cpu.run(2)
    raise "loop sum" unless cpu.a == total
    if total == 6
      raise "JR NZ not taken" unless cpu.step == 7 && cpu.pc == 8
    else
      raise "JR NZ taken" unless cpu.step == 12 && cpu.pc == 4
    end
  end
  raise "end of loop" unless cpu.run(2) == :halted && cpu.pc == 12 && cpu.t_states == 86
  raise "stored sum" unless cpu.b == 0 && ram.read8(0x8000) == 6
  check_flags(cpu, 0x42)
end

test_add
test_decrement
test_subtract_and_compare
test_relative_jumps
test_countdown_loop
puts "OK"
