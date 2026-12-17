require 'software_version/version'

# Comparison of software versions, generic or specific to a packaging system.
module SoftwareVersion
  # Compares FreeBSD package versions the way `pkg version -t` does
  # (libpkg/pkg_version.c): port epoch first, then the version, then the
  # port revision. Like pkg, it also takes a package name, and only keeps what
  # follows the last -: nginx-1.26.2_1,3 = 1.26.2_1,3.
  #
  # One exception to pkg: a trailing ^ stands, as in Version, for the highest
  # version that starts with what precedes it, so that ranges like
  # `>= 1.0, <= 1.0^` match every 1.0 subversion: 1.0.5, 1.0p1 or 1.0_3.
  # A port revision has no subversion, so 1.0_3^ = 1.0_3.
  # pkg reads ^ as a separator.
  class FreebsdPkg < Version
    # Rank of a plain letter in the letter field: a = 2, b = 3… so that pl (0)
    # sorts before every letter (ABASE in get_component).
    LETTERS = ('a'..'z').each_with_index.to_h { |letter, index| [letter, index + 2] }.freeze

    # Special words, which open a new triplet even right after a number:
    # 1.2beta1 < 1.2, but 1.2b1 > 1.2. pl sorts before every letter.
    STAGES = {
      'pl' => 0,
      'snap' => LETTERS['s'],
      'alpha' => LETTERS['a'],
      'beta' => LETTERS['b'],
      'pre' => LETTERS['p'],
      'rc' => LETTERS['r']
    }.freeze

    # What a missing component counts as, so that 1.0 = 1.0.0.
    EMPTY_COMPONENT = [0, 0, 0].freeze

    MAX = Float::INFINITY

    # Port revision and port epoch: the last _, then the last , after it, like
    # split_version in libpkg/pkg_version.c.
    REVISION = /_([^_]*)\z/
    EPOCH = /,([^,_]*)\z/

    # Tokens of get_component: a number, a run of letters, a *, a +, or a run of
    # separators, which are all the other characters.
    TOKEN = /\d+|[a-zA-Z]+|\*|\+|[^\da-zA-Z*+]+/

    private_constant :LETTERS, :STAGES, :EMPTY_COMPONENT, :MAX, :REVISION, :EPOCH, :TOKEN

    def <=>(other)
      other = SoftwareVersion.FreebsdPkg(other)

      cmp = epoch <=> other.epoch
      cmp = compare_components(components, other.components) if cmp.zero?
      cmp = revision <=> other.revision if cmp.zero?
      cmp
    end

    def epoch
      @epoch ||= plain[EPOCH, 1].to_i
    end

    def revision
      @revision ||= plain[REVISION, 1].to_i
    end

    protected

    # Blocks separated by +, each a list of [number, letter, patch level]
    # triplets: 1.2p1+3 gives [[[1, 0, 0], [2, 17, 1]], [[3, 0, 0]]].
    def components
      @components ||= parse_components(core.scan(TOKEN)).tap { |blocks| raise_to_max(blocks.last) if max? }
    end

    # Tokens of the core only, so that #major, #minor and #patch, inherited from
    # Version, leave out the port revision and the port epoch. They still follow
    # the generic rules, not the letters of pkg: 1.2p1 and 1.2.p1 both give 1.2.1.
    def tokens
      @tokens ||= parse(core)
    end

    private

    def max?
      @v.to_s.end_with?('^') && !plain.match?(REVISION)
    end

    # What follows the last -, where pkg expects the package name to end,
    # without the trailing ^.
    def plain
      @plain ||= @v.to_s.delete_suffix('^').rpartition('-').last
    end

    # The version without the port revision and the port epoch.
    def core
      @core ||= plain.sub(Regexp.union(REVISION, EPOCH), '')
    end

    # Compares the blocks separated by + pairwise, then the triplets of each
    # pair, a missing block or triplet counting as empty: 1.0+2 < 1.0.1, but
    # 1.0+2 > 1.0.
    def compare_components(left_blocks, right_blocks)
      [left_blocks.length, right_blocks.length].max.times do |i|
        cmp = compare_block(left_blocks.fetch(i, []), right_blocks.fetch(i, []))
        return cmp unless cmp.zero?
      end
      0
    end

    def compare_block(left, right)
      length = [left.length, right.length].max
      pad(left, length) <=> pad(right, length)
    end

    def pad(list, length)
      list + ([EMPTY_COMPONENT] * (length - list.length))
    end

    # Groups the tokens into triplets, following the rules described above
    # get_component in libpkg/pkg_version.c.
    def parse_components(version_tokens)
      result = [[]]
      current = nil # Triplet being read, nil between two components.
      skipping = false # After a *, the rest of the block is ignored.
      version_tokens.each do |token|
        next if skipping && token != '+'

        case token
        when /\A\d/
          if current
            # Digits are grouped, so a number inside a triplet follows its letter.
            current[2] = token.to_i
            result.last << current
            current = nil
          else
            current = [token.to_i, 0, 0]
          end
        when /\A[a-zA-Z]/
          word = token.downcase
          if STAGES.key?(word)
            result.last << current if current
            current = [-1, STAGES[word], -1]
          elsif current
            current[1] = LETTERS[word[0]]
            current[2] = -1
          else
            current = [-1, LETTERS[word[0]], -1]
          end
        when '*'
          result.last << current if current
          result.last << [-2, 0, 0]
          current = nil
          skipping = true
        when '+'
          result.last << current if current
          current = nil
          skipping = false
          result << []
        else
          # Separators close the current triplet. At the start of a block, they
          # count as a component below 0.
          result.last << current if current
          result.last << [-1, 0, 0] if result.last.empty?
          current = nil
        end
      end
      result.last << current if current
      result
    end

    # Applies a trailing ^ to the end of the last block.
    def raise_to_max(block)
      number, letter, level = block.last
      if number && letter.zero? && level.zero?
        # A number alone: 1.0^ is above 1.0.5 and 1.0p1.
        block[-1] = [number, MAX, MAX]
      elsif level == -1
        # A letter without patch level: 1.0a^ is above 1.0a5, below 1.0b.
        block[-1] = [number, letter, MAX]
      else
        # A complete triplet, or none: 1.0a1^ is above 1.0a1.5, below 1.0a2.
        block << [MAX, 0, 0]
      end
    end
  end

  def FreebsdPkg(version)
    version.is_a?(FreebsdPkg) ? version : FreebsdPkg.new(version)
  end
  module_function :FreebsdPkg
end
