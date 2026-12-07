require_relative "../lib/zeppatch/ram"
require_relative "../lib/zeppatch/cpu"
require_relative "../lib/zeppatch/recording_ports"

ram = Zeppatch::RAM.new
program = [
  0x3E, 0x00,       # 0000  LD A, 0
  0x06, 0x03,       # 0002  LD B, 3
  0x80,             # 0004  ADD A, B
  0x05,             # 0005  DEC B
  0x20, 0xFC,       # 0006  JR NZ, 0x0004
  0x32, 0x00, 0x80, # 0008  LD (0x8000), A
  0xD3, 0x10,       # 000B  OUT (0x10), A
  0x76              # 000D  HALT
]
program.each_with_index do |byte, addr|
  ram.write8(addr, byte)
end

ports = Zeppatch::RecordingPorts.new(0x42)
cpu = Zeppatch::CPU.new(ram, ports: ports)
count = 0
until cpu.halted?
  cpu.step
  count += 1
end
ports.events.each do |event|
  direction, port, value = event
  printf("%s port=%04X value=%02X\n", direction.to_s, port, value)
end
printf("HALT (%d instructions, %d T) [8000]=%02X\n", count, cpu.t_states, ram.read8(0x8000))
