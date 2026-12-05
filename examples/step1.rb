require_relative "../lib/zeppatch/ram"
require_relative "../lib/zeppatch/cpu"

ram = Zeppatch::RAM.new
ram.write8(0, 0x00) # NOP
ram.write8(1, 0x3E) # LD A, n
ram.write8(2, 0x2A) # n
ram.write8(3, 0x76) # HALT

cpu = Zeppatch::CPU.new(ram)
until cpu.halted?
  elapsed = cpu.step
  printf("PC=%04X A=%02X %d T\n", cpu.pc, cpu.a, elapsed)
end
puts "HALT (#{cpu.t_states} T)"
