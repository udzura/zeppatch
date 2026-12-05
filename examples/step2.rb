require_relative "../lib/zeppatch/ram"
require_relative "../lib/zeppatch/cpu"

ram = Zeppatch::RAM.new
program = [
  0x21, 0x34, 0x12, # LD HL, 0x1234
  0x36, 0x2A,       # LD (HL), 0x2A
  0x7E,             # LD A, (HL)
  0x32, 0x00, 0x80, # LD (0x8000), A
  0x76              # HALT
]
program.each_with_index do |byte, addr|
  ram.write8(addr, byte)
end

cpu = Zeppatch::CPU.new(ram)
until cpu.halted?
  elapsed = cpu.step
  printf("PC=%04X HL=%04X A=%02X [1234]=%02X [8000]=%02X %d T\n",
         cpu.pc, cpu.hl, cpu.a, ram.read8(0x1234), ram.read8(0x8000), elapsed)
end
puts "HALT (#{cpu.t_states} T)"
