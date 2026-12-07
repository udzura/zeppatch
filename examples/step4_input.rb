require_relative "../lib/zeppatch/ram"
require_relative "../lib/zeppatch/cpu"

ram = Zeppatch::RAM.new
program = [0x3E, 0x12, 0xDB, 0x34, 0x76] # LD A, 0x12 / IN A, (0x34) / HALT
program.each_with_index do |byte, addr|
  ram.write8(addr, byte)
end

cpu = Zeppatch::CPU.new(ram, ports: Zeppatch::NullPorts.new)
cpu.run(3)
printf("A=%02X (%d T)\n", cpu.a, cpu.t_states)
