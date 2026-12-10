# frozen_string_literal: true

require "optparse"

module A11y
  module Lint
    # Command-line interface for running accessibility linting.
    class CLI
      # @param argv [Array<String>] command-line arguments: options
      #   followed by file or directory paths
      # @param stdout [IO] receives offenses and the summary
      # @param stderr [IO] receives warnings
      def initialize(argv, stdout: $stdout, stderr: $stderr)
        @argv = argv
        @stdout = stdout
        @stderr = stderr
        @config_path = nil
      end

      # Lints the files named on the command line and prints the results.
      #
      # @return [Integer] the process exit status: 1 if any offenses
      #   were found, 0 otherwise
      def run
        parse_options!
        files = resolve_files(@argv)

        if files.empty?
          @stderr.puts("No .erb or .rb files found")
          return 0
        end

        offenses = lint_files(files)
        print_results(offenses)

        offenses.empty? ? 0 : 1
      end

      private

      def parse_options!
        option_parser.parse!(@argv)
      end

      def option_parser
        OptionParser.new do |opts|
          opts.banner = "Usage: a11y-lint [options] [file_or_directory ...]"

          opts.on("-v", "--version", "Show version") do
            @stdout.puts(A11y::Lint::VERSION)
            exit 0
          end

          opts.on("-c", "--config PATH", "Path to configuration file") do |path|
            @config_path = path
          end

          opts.on("-h", "--help", "Show help") do
            @stdout.puts(opts)
            exit 0
          end
        end
      end

      # @param paths [Array<String>] files and directories; defaults to
      #   the current directory when empty
      # @return [Array<String>] the sorted paths of the files to lint
      def resolve_files(paths)
        paths = ["."] if paths.empty?
        paths.flat_map { |path| expand_path(path) }.sort
      end

      # @param path [String] a file or directory
      # @return [Array<String>] the file itself, or every `.erb` and
      #   `.rb` file under the directory; empty if the path doesn't exist
      def expand_path(path)
        if File.directory?(path)
          Dir.glob(File.join(path, "**", "*.{erb,rb}"))
        elsif File.file?(path)
          [path]
        else
          @stderr.puts("Warning: #{path} not found, skipping")
          []
        end
      end

      # @param files [Array<String>] paths of the files to lint
      # @return [Array<Offense>]
      def lint_files(files)
        configuration = load_configuration
        erb_runner = ErbRunner.new(configuration:)
        phlex_runner = PhlexRunner.new(configuration:)

        files.flat_map do |file|
          source = File.read(file)
          runner = runner_for(file, erb_runner, phlex_runner)
          runner.run(source, filename: file)
        end
      end

      def runner_for(file, erb_runner, phlex_runner)
        case File.extname(file)
        when ".rb" then phlex_runner
        else erb_runner
        end
      end

      def load_configuration
        Configuration.load(@config_path, search_path: @argv.first || ".")
      end

      def print_results(offenses)
        offenses.each { |offense| print_offense(offense) }
        @stdout.puts(summary_message(offenses.length))
      end

      def print_offense(offense)
        @stdout.puts(
          "#{offense.filename}:#{offense.line} " \
          "[#{offense.rule}] #{offense.message}"
        )
      end

      def summary_message(count)
        return "No offenses found" if count.zero?

        "#{count} offense#{"s" unless count == 1} found"
      end
    end
  end
end
