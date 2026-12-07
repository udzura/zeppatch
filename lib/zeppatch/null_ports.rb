module Zeppatch
  class NullPorts
    def input(_port)
      0xFF
    end

    def output(_port, _value)
      nil
    end
  end
end
