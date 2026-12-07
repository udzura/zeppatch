module Zeppatch
  class RecordingPorts
    attr_reader :events

    def initialize(input_value)
      @input_value = input_value & 0xFF
      @events = []
    end

    def input(port)
      @events << [:input, port, @input_value]
      @input_value
    end

    def output(port, value)
      @events << [:output, port, value]
    end
  end
end
