require_relative "../lib/zeppatch/ram"
require_relative "../lib/zeppatch/cpu"

def test_ram
  ram = Zeppatch::RAM.new
  ram.write8(0, 0xAB)
  ram.write8(0xFFFF, 0x100)
  raise "byte wrap" unless ram.read8(0xFFFF) == 0
  raise "read address wrap" unless ram.read8(0x10000) == 0xAB

  ram.write8(0x10000, -1)
  raise "write address wrap" unless ram.read8(0) == 0xFF
  raise "unwritten byte" unless ram.read8(1) == 0
end

def sample_cpu
  ram = Zeppatch::RAM.new
  [0x00, 0x3E, 0x2A, 0x76].each_with_index do |byte, addr|
    ram.write8(addr, byte)
  end
  Zeppatch::CPU.new(ram)
end

def test_step
  cpu = sample_cpu
  raise "NOP" unless cpu.step == 4 && cpu.pc == 1 && cpu.a == 0
  raise "LD A, n" unless cpu.step == 7 && cpu.pc == 3 && cpu.a == 0x2A
  raise "early halt" if cpu.halted?
  raise "HALT" unless cpu.step == 4 && cpu.pc == 4 && cpu.a == 0x2A
  raise "halt state" unless cpu.halted? && cpu.t_states == 15
  raise "step after HALT" unless cpu.step == 0 && cpu.pc == 4 && cpu.t_states == 15
end

def test_run
  cpu = sample_cpu
  raise "zero budget" unless cpu.run(0) == :limit_reached && cpu.pc == 0
  raise "instruction limit" unless cpu.run(2) == :limit_reached
  raise "state at limit" unless cpu.pc == 3 && cpu.t_states == 11 && !cpu.halted?
  raise "HALT at limit" unless cpu.run(1) == :halted && cpu.t_states == 15

  cpu = sample_cpu
  raise "HALT before limit" unless cpu.run(10) == :halted && cpu.pc == 4 && cpu.t_states == 15
end

def test_fetch_wrap
  ram = Zeppatch::RAM.new
  ram.write8(0xFFFF, 0x3E)
  ram.write8(0x0000, 0x76)
  cpu = Zeppatch::CPU.new(ram, 0xFFFF)
  raise "immediate across address wrap" unless cpu.step == 7 && cpu.pc == 1
  raise "immediate is data" unless cpu.a == 0x76 && !cpu.halted?
  raise "NOP preserves A" unless cpu.step == 4 && cpu.a == 0x76
end

def test_unsupported_opcode
  ram = Zeppatch::RAM.new
  ram.write8(0xFFFF, 0xED)
  cpu = Zeppatch::CPU.new(ram, 0xFFFE)
  begin
    cpu.run(2)
  rescue RuntimeError => e
    raise "wrong diagnostic" unless e.message == "Unsupported opcode 0xED at 0xFFFF"
    raise "state after error" unless cpu.pc == 0xFFFF && cpu.t_states == 4 && !cpu.halted?
    return
  end
  raise "unsupported opcode did not stop execution"
end

test_ram
test_step
test_run
test_fetch_wrap
test_unsupported_opcode
puts "OK"
