require_relative "../lib/zeppatch/ram"
require_relative "../lib/zeppatch/cpu"

ram = Zeppatch::RAM.new
program = [
  0x3E, 0x00,       # 0000  LD A, 0
  0x06, 0x03,       # 0002  LD B, 3
  0x80,             # 0004  ADD A, B
  0x05,             # 0005  DEC B
  0x20, 0xFC,       # 0006  JR NZ, 0x0004
  0x32, 0x00, 0x80, # 0008  LD (0x8000), A
  0x76              # 000B  HALT
]
program.each_with_index do |byte, addr|
  ram.write8(addr, byte)
end

cpu = Zeppatch::CPU.new(ram)
until cpu.halted?
  start_pc = cpu.pc
  elapsed = cpu.step
  printf("PC=%04X -> %04X A=%02X B=%02X F=%02X Z=%d %2d T\n",
         start_pc, cpu.pc, cpu.a, cpu.b, cpu.f, cpu.zero_flag? ? 1 : 0, elapsed)
end
printf("HALT (%d T) [8000]=%02X\n", cpu.t_states, ram.read8(0x8000))
