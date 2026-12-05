module Zeppatch
  class CPU
    attr_reader :pc, :a, :t_states

    def initialize(memory, pc = 0)
      @memory = memory
      @pc = pc & 0xFFFF
      @a = 0
      @halted = false
      @t_states = 0
    end

    def halted?
      @halted
    end

    def step
      return 0 if @halted

      start_pc = @pc
      opcode = fetch8
      elapsed = case opcode
                when 0x00 # NOP
                  4
                when 0x3E # LD A, n
                  @a = fetch8
                  7
                when 0x76 # HALT
                  @halted = true
                  4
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
  end
end
