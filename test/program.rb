require_relative "../lib/zeppatch/ram"
require_relative "../lib/zeppatch/cpu"

def load_program(ram, bytes, start = 0, ports: Zeppatch::NullPorts.new)
  bytes.each_with_index do |byte, offset|
    ram.write8(start + offset, byte)
  end
  Zeppatch::CPU.new(ram, start, ports: ports)
end
