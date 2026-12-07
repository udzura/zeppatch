require_relative "program"
require_relative "../lib/zeppatch/recording_ports"

def test_sum_output
  ram = Zeppatch::RAM.new
  ports = Zeppatch::RecordingPorts.new(0x42)
  cpu = load_program(ram, [
    0x3E, 0, 0x06, 3,       # LD A, 0 / LD B, 3
    0x80, 0x05, 0x20, 0xFC, # ADD A, B / DEC B / JR NZ, 0x0004
    0x32, 0, 0x80,          # LD (0x8000), A
    0xD3, 0x10, 0x76        # OUT (0x10), A / HALT
  ], ports: ports)
  cpu.run(12)
  raise "before OUT" unless cpu.pc == 0x000B && ports.events.empty?
  raise "OUT timing" unless cpu.step == 11 && cpu.pc == 0x000D
  raise "OUT registers" unless cpu.a == 6 && cpu.b == 0 && cpu.f == 0x42
  raise "14 instructions" unless cpu.run(1) == :halted && cpu.pc == 0x000E && cpu.t_states == 97
  raise "stored sum" unless ram.read8(0x8000) == 6
  raise "sum output" unless ports.events == [[:output, 0x0610, 6]]
end

def test_port_exchange
  ram = Zeppatch::RAM.new
  program = [0x3E, 0x12, 0xDB, 0x34, 0x76]
  ports = Zeppatch::RecordingPorts.new(0x42)
  cpu = load_program(ram, program, ports: ports)
  cpu.step
  raise "IN timing" unless cpu.step == 11 && cpu.pc == 4
  raise "input byte" unless cpu.a == 0x42 && ports.events == [[:input, 0x1234, 0x42]]
  raise "HALT after IN" unless cpu.run(1) == :halted && cpu.t_states == 22

  cpu = load_program(ram, program, ports: Zeppatch::NullPorts.new)
  raise "fixed input" unless cpu.run(3) == :halted && cpu.a == 0xFF && cpu.t_states == 22
end

def test_io_order_and_flags
  ram = Zeppatch::RAM.new
  ram.write8(0x1234, 0xA5)
  ram.write8(0x4234, 0x5A)
  ports = Zeppatch::RecordingPorts.new(0x42)
  cpu = load_program(ram, [
    0x3E, 0x12, 0x06, 0x12, 0xB8, # LD A, 0x12 / LD B, 0x12 / CP B (Z and N set)
    0xD3, 0x34, 0xDB, 0x34,       # OUT then IN, both at port 0x1234
    0xD3, 0x34                    # OUT at 0x4234 with the new A
  ], ports: ports)
  cpu.run(3)
  raise "OUT changed flags" unless cpu.step == 11 && cpu.f == 0x42
  raise "IN changed flags" unless cpu.step == 11 && cpu.f == 0x42
  cpu.step
  raise "I/O order" unless ports.events == [
    [:output, 0x1234, 0x12], [:input, 0x1234, 0x42], [:output, 0x4234, 0x42]
  ]
  raise "I/O wrote to RAM" unless ram.read8(0x1234) == 0xA5 && ram.read8(0x4234) == 0x5A
end

test_sum_output
test_port_exchange
test_io_order_and_flags
puts "OK"
