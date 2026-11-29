# frozen_string_literal: true

require "io/console"

module RSpec
  module Conductor
    module Util
      module ANSI
        module_function

        ANSI_SEQUENCE_REGEX = /\e\[[0-9;]*[a-zA-Z]/
        VISIBLE_CHAR_GROUP_REGEX = /#{ANSI_SEQUENCE_REGEX}*[^\e]|#{ANSI_SEQUENCE_REGEX}+/

        # Everything that is not displayable text: CSI, OSC, DCS/APC/PM/SOS,
        # character-set designators, and unknown two-byte escapes.
        SANITIZE_SEQUENCE_REGEX = /
          \e\[[0-?]*[ -\/]*[@-~]|
          \e\](?:[^\x07\e]|\e(?!\\))*(?:\x07|\e\\|\z)|
          \e[PX^_](?:[^\e]|\e(?!\\))*(?:\e\\|\z)|
          \e[()*+\-.\/][0-~]|
          \e[\s\S]
        /mx

        # Control characters that should not be displayed. Newline and tab are
        # preserved so multi-line messages keep working.
        SANITIZE_CONTROL_REGEX = /[\x00-\x08\x0B-\x1F\x7F\u0080-\u009F]/
        COLOR_CODES = {
          # Reset
          reset: "0",

          # Styles
          bold: "1",
          dim: "2",
          italic: "3",
          underline: "4",
          blink: "5",
          inverse: "7",
          hidden: "8",
          strikethrough: "9",

          # Foreground colors
          black: "30",
          red: "31",
          green: "32",
          yellow: "33",
          blue: "34",
          magenta: "35",
          cyan: "36",
          white: "37",

          # Bright foreground colors
          bright_black: "90",
          bright_red: "91",
          bright_green: "92",
          bright_yellow: "93",
          bright_blue: "94",
          bright_magenta: "95",
          bright_cyan: "96",
          bright_white: "97",

          # Background colors
          bg_black: "40",
          bg_red: "41",
          bg_green: "42",
          bg_yellow: "43",
          bg_blue: "44",
          bg_magenta: "45",
          bg_cyan: "46",
          bg_white: "47",

          # Bright background colors
          bg_bright_black: "100",
          bg_bright_red: "101",
          bg_bright_green: "102",
          bg_bright_yellow: "103",
          bg_bright_blue: "104",
          bg_bright_magenta: "105",
          bg_bright_cyan: "106",
          bg_bright_white: "107",
        }.freeze

        def colorize(string, colors, reset: true)
          [
            "\e[",
            Array(colors).map { |color| color_code(color) }.join(";"),
            "m",
            string,
            reset ? "\e[#{color_code(:reset)}m" : nil,
          ].join
        end

        def color_code(color)
          COLOR_CODES.fetch(color, COLOR_CODES[:reset])
        end

        def cursor_up(n = 1)
          n.positive? ? "\e[#{n}A" : ""
        end

        def cursor_down(n = 1)
          n.positive? ? "\e[#{n}B" : ""
        end

        def cursor_forward(n = 1)
          n.positive? ? "\e[#{n}C" : ""
        end

        def cursor_back(n = 1)
          n.positive? ? "\e[#{n}D" : ""
        end

        def cursor_column(col)
          "\e[#{col}G"
        end

        def cursor_end_of_line
          "\e[999C"
        end

        def clear_line
          "\e[2K\r"
        end

        def clear_line_forward
          "\e[K"
        end

        # sticks invisible characters to visible ones when splitting (so that an ansi color code doesn't get split mid-way)
        def split_visible_char_groups(string)
          string.scan(VISIBLE_CHAR_GROUP_REGEX)
        end

        # Strips every escape sequence and non-printing control character.
        # This is what userland text (worker output, example descriptions,
        # failure messages) goes through before it reaches the TUI.
        def sanitize(string)
          return unless string

          string.gsub(SANITIZE_SEQUENCE_REGEX, "").gsub(SANITIZE_CONTROL_REGEX, "")
        end

        def visible_chars(string)
          sanitize(string)
        end

        def tty_width(io = $stdout)
          return 80 unless io.tty?

          width = io.winsize[1].to_i
          return 40 if width < 40 # work around some badly behaved ci environments

          width
        end

        def tty_height(io = $stdout)
          return 50 unless io.tty?

          height = io.winsize[0].to_i
          return 10 if height < 10 # work around some badly behaved ci environments

          height
        end
      end
    end
  end
end
