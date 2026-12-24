# frozen_string_literal: true

require 'json'
require 'parsanol'
require 'parsanol/parg'
require 'set'

module Rng
  # RNC (RELAX NG Compact Syntax) parser front door.
  #
  # The grammar is PARG: grammar/rnc.parg is the single source of truth,
  # grammar/rnc.artifact.json its compiled form (regenerate with
  # `rake parg`). Loading the committed artifact avoids compiling the
  # text; its embedded source binds it to the .parg, and a missing or
  # drifted artifact falls back to compiling the source.
  class RncParser
    GRAMMAR_PATH = File.expand_path('grammar/rnc.parg', __dir__)
    ARTIFACT_PATH = File.expand_path('grammar/rnc.artifact.json', __dir__)
    ENTRY = 'grammar_wrapper'
    GRAMMAR_ENTRY = 'grammar_rule'
    PATTERNS_ENTRY = 'patterns_scope'

    # One entry of the compiled grammar; +parse+ returns the tree for
    # that entry exactly as RncParser#parse does for the root entry.
    class Entry
      def initialize(artifact, name)
        @artifact = artifact
        @name = name
      end

      def parse(input)
        @artifact.parse(@name, input)
      end
    end

    class << self
      def artifact
        @artifact ||= load_artifact || compile_artifact
      end

      # The committed artifact is used only when its embedded source is
      # byte-identical to the current .parg; otherwise the source compiles.
      def load_artifact
        return unless File.exist?(ARTIFACT_PATH)

        envelope = JSON.parse(File.read(ARTIFACT_PATH, encoding: 'UTF-8'))
        return unless envelope['source'] == File.read(GRAMMAR_PATH, encoding: 'UTF-8')

        Parsanol::PARG::Artifact.new(
          envelope, ARTIFACT_PATH, File.dirname(ARTIFACT_PATH)
        )
      end

      def compile_artifact
        document = Parsanol::PARG::Parser.new(
          File.read(GRAMMAR_PATH, encoding: 'UTF-8')
        ).parse
        Parsanol::PARG::Artifact.new(
          Parsanol::PARG::Compiler.compile(document).envelope, nil, nil
        )
      end

      # Helper method to extract clean string without Parsanol position markers
      def extract_string(obj)
        if obj.respond_to?(:str)
          # Parsanol::Slice - use .str to get clean string
          obj.str
        elsif obj.is_a?(String)
          obj
        else
          obj.to_s
        end
      end

      # Class method to parse a file with include resolution
      def parse_file(file_path, base_dir = nil, visited_files = Set.new)
        IncludeProcessor.new.parse_file(file_path, base_dir, visited_files)
      end

      # Pre-process RNC input to resolve hex escapes (\x{HHHHHH})
      # outside of string literals. This allows keywords to contain hex escapes
      # (e.g., \x{65}l\x{00065}ment = "element").
      # String literals keep their hex escapes for the parser to handle,
      # because control characters like \x{A} (newline) are forbidden inside
      # single-line quoted strings and must remain escaped.
      def preprocess_hex_escapes(input)
        result = +''
        i = 0
        while i < input.length
          # Triple-quoted strings: copy verbatim
          if input[i, 3] == '"""'
            end_idx = input.index('"""', i + 3)
            end_idx ||= input.length - 3
            result << input[i..(end_idx + 2)]
            i = end_idx + 3
          elsif input[i, 3] == "'''"
            end_idx = input.index("'''", i + 3)
            end_idx ||= input.length - 3
            result << input[i..(end_idx + 2)]
            i = end_idx + 3
          # Single-line double-quoted string: copy verbatim
          elsif input[i] == '"'
            j = i + 1
            while j < input.length && input[j] != '"'
              j += 1 if input[j] == '\\' && j + 1 < input.length # skip escaped char
              j += 1
            end
            result << input[i..j]
            i = j + 1
          # Single-line single-quoted string: copy verbatim
          elsif input[i] == "'"
            j = i + 1
            while j < input.length && input[j] != "'"
              j += 1 if input[j] == '\\' && j + 1 < input.length # skip escaped char
              j += 1
            end
            result << input[i..j]
            i = j + 1
          # Comment: copy verbatim to end of line
          elsif input[i] == '#'
            j = input.index("\n", i) || input.length
            result << input[i...j]
            i = j
          # Hex escape outside string: decode it
          elsif input[i] == '\\' && input[i + 1] == 'x' && input[i + 2] == '{'
            end_brace = input.index('}', i + 3)
            if end_brace
              hex = input[(i + 3)...end_brace]
              if hex.match?(/\A[0-9a-fA-F]{1,6}\z/)
                code_point = hex.to_i(16)
                if code_point <= 0x10FFFF && !code_point.between?(0xD800, 0xDFFF) &&
                   code_point >= 0x20 # Reject control characters outside strings
                  result << [code_point].pack('U')
                  i = end_brace + 1
                  next
                end
              end
            end
            # Not a valid hex escape, copy as-is
            result << input[i]
            i += 1
          else
            result << input[i]
            i += 1
          end
        end
        result
      end

      # Parse RNC content into a Grammar.
      #
      # Delegates to {IncludeProcessor#parse_content} so that this entry point
      # and {Rng.parse_rnc} share a single canonical pipeline. With no location,
      # include directives are not resolved.
      def parse(input)
        IncludeProcessor.new.parse_content(input)
      end

      # Convert RNG schema to RNC
      def to_rnc(schema)
        RncBuilder.new.build(schema)
      end

      # Convert parse tree to RNG XML
      def convert_to_rng(tree)
        RncToRngConverter.new.convert(tree)
      end
    end

    # Parse RNC content with the grammar's root entry.
    def parse(input)
      self.class.artifact.parse(ENTRY, input)
    end

    # The grammar (start + includes + patterns) entry, for callers that
    # parse a grammar block's content in isolation.
    def grammar
      @grammar ||= Entry.new(self.class.artifact, GRAMMAR_ENTRY)
    end
  end
end
