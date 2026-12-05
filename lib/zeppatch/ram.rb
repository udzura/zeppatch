module Zeppatch
  class RAM
    def initialize
      @bytes = Array.new(65_536, 0)
    end

    def read8(addr)
      @bytes[addr & 0xFFFF]
    end

    def write8(addr, value)
      @bytes[addr & 0xFFFF] = value & 0xFF
    end
  end
end
